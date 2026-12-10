;;; browser.el --- eww-first browsing, external browser by exception -*- lexical-binding: t; -*-

;;; External browser — resolved on first use from a preference-ordered list.
;; Each spec names ONE way to launch a browser:
;;   :exec PROG       native binary on `exec-path'
;;   :flatpak ID      Flatpak app (system or --user install)
;;   :app-ids LIST    window app_ids (literal, case-insensitive);
;;                    default: (PROG) or (ID)
;;   :cdp t           Chromium-family: launch with --remote-debugging-port
;; First spec that resolves wins.
(defvar jb/browser-debug-port 9222
  "CDP remote debugging port for Chromium-family browsers.")

(defvar jb/external-browser-candidates
  '((:exec "chromium"         :app-ids ("chromium" "chromium-browser") :cdp t)
    (:exec "chromium-browser" :app-ids ("chromium" "chromium-browser") :cdp t)
    (:flatpak "io.github.ungoogled_software.ungoogled_chromium" :cdp t)
    (:flatpak "org.chromium.Chromium" :cdp t)
    (:exec "librewolf")
    (:flatpak "io.gitlab.librewolf-community")
    (:exec "firefox")
    (:flatpak "org.mozilla.firefox"))
  "Browser launch specs in order of preference.")

(defvar jb/external-browser nil
  "Resolved browser: plist (:command LIST :app-ids LIST :cdp BOOL).
nil means detect from `jb/external-browser-candidates' on first use.
Set it directly to bypass detection.")

(defconst jb/flatpak-app-roots
  '("/var/lib/flatpak/app/" "~/.local/share/flatpak/app/")
  "Where Flatpak installs apps, system-wide and per-user.")

(defun jb/flatpak-installed-p (id)
  "Non-nil if Flatpak app ID is installed. Filesystem check, no subprocess."
  (and (executable-find "flatpak")
       (seq-some (lambda (root) (file-directory-p (expand-file-name id root)))
                 jb/flatpak-app-roots)))

(defun jb/browser-resolve (spec)
  "Return a resolved browser plist for SPEC if it exists on this system."
  (let* ((exec (plist-get spec :exec))
         (fp   (plist-get spec :flatpak))
         (cmd  (cond ((and exec (executable-find exec)) (list exec))
                     ((and fp (jb/flatpak-installed-p fp))
                      (list "flatpak" "run" fp)))))
    (when cmd
      (list :command cmd
            :app-ids (or (plist-get spec :app-ids) (list (or exec fp)))
            :cdp     (plist-get spec :cdp)))))

(defun jb/external-browser-get ()
  "Return the resolved external browser, detecting it on first call."
  (or jb/external-browser
      (setq jb/external-browser
            (or (seq-some #'jb/browser-resolve jb/external-browser-candidates)
                (user-error "No browser found; edit `jb/external-browser-candidates'")))))

(defun jb/external-browser-redetect ()
  "Forget the cached browser and detect again."
  (interactive)
  (setq jb/external-browser nil)
  (message "External browser: %S" (plist-get (jb/external-browser-get) :command)))

;;; Focus — one backend per compositor, chosen by which one is actually alive.
;; Env vars alone lie: a long-lived daemon or the systemd user manager can
;; carry SWAYSOCK from a dead sway session into GNOME. Require the binary
;; AND a live IPC socket. GNOME needs no backend: grand-theft-focus turns
;; the browser's activation request into focus.
(defun jb/app-ids-pcre (ids)
  "PCRE matching any of IDS exactly, case-insensitively (sway, Hyprland)."
  (format "(?i)^(%s)$"
          (mapconcat (lambda (s)
                       (replace-regexp-in-string "[][.^$|()*+?{}\\]" "\\\\\\&" s))
                     ids "|")))

(defun jb/compositor ()
  "Return the live compositor we can drive: `sway', `hyprland', or nil."
  (let ((sway (getenv "SWAYSOCK"))
        (hypr (getenv "HYPRLAND_INSTANCE_SIGNATURE"))
        (run  (getenv "XDG_RUNTIME_DIR")))
    (cond
     ((and sway (file-exists-p sway) (executable-find "swaymsg"))
      'sway)
     ((and hypr run
           (file-exists-p (expand-file-name (format "hypr/%s/.socket.sock" hypr) run))
           (executable-find "hyprctl"))
      'hyprland))))

(defun jb/focus-external-browser ()
  "Raise the external browser via the running compositor, if we can drive one."
  (let ((ids (plist-get (jb/external-browser-get) :app-ids)))
    (pcase (jb/compositor)
      ('sway
       (call-process "swaymsg" nil 0 nil
                     (format "[app_id=\"%s\"] focus" (jb/app-ids-pcre ids))))
      ('hyprland
       (call-process "hyprctl" nil 0 nil "dispatch" "focuswindow"
                     (concat "class:" (jb/app-ids-pcre ids)))))))

(defun jb/browse-url-external (url &rest _args)
  "Open URL in the external browser, detached from Emacs, then focus it."
  (let* ((b   (jb/external-browser-get))
         (cmd (plist-get b :command)))
    (apply #'call-process (car cmd) nil 0 nil
           (append (cdr cmd)
                   (when (plist-get b :cdp)
                     (list (format "--remote-debugging-port=%d"
                                   jb/browser-debug-port)))
                   (list url)))
    (when (jb/compositor)
      (run-with-timer 0.15 nil #'jb/focus-external-browser))))

(defun jb/browse-url-mpv (url &rest _args)
  "Open URL in mpv, detached from Emacs."
  (call-process "mpv" nil 0 nil url))

(defun jb/browse-url-pdf (url &rest _args)
  "Fetch remote PDF and open it in pdf-tools."
  (let ((tmp (make-temp-file "emacs-pdf-" nil ".pdf")))
    (url-copy-file url tmp t)
    (find-file-other-window tmp)
    (pdf-view-mode)))

;;; Routing
(defvar jb/external-domains
  '("github.com" "gitlab.com" "codeberg.org" "forge.labrynth.org"
    "google.com" "annas-archive.gl" "search.nixos.org" "toys.whereis.social"
    "goodreads.com" "youtube.com" "reddit.com" "kagi.com"
    "perplexity.ai" "wolframalpha.com" "sourcegraph.com" "interactivebrokers.com"
    "archive.org" "yandex.com" "searx.labrynth.org" "127.0.0.1:4433"
    "wikipedia.org" "youtu.be" "x.com" "bsky.app" "threads.com" "mastodon.social")
  "Domains (and their subdomains) that go to the external browser, not eww.")

(defconst jb/url-tail "\\(?:[?#]\\|\\'\\)"
  "Matches end of URL path: query, fragment, or end of string.")

(defun jb/domains-regexp (domains)
  "Anchored regexp matching DOMAINS and any subdomain of them."
  (concat "\\`https?://\\(?:[^/?#]*\\.\\)?"
          (regexp-opt domains)
          "\\(?:[:/?#]\\|\\'\\)"))

;; First match wins. File type beats domain (archive.org PDF -> pdf-tools).
;; Every key must be a regexp, not a predicate: eww-use-browse-url is built from them.
(setq browse-url-handlers
      `((,(concat "\\.mp4" jb/url-tail) . jb/browse-url-mpv)
        (,(concat "\\.pdf" jb/url-tail) . jb/browse-url-pdf)
        ("\\`gemini://" . elpher-browse-url-elpher)
        ("\\`gopher://" . elpher-browse-url-elpher)
        (,(jb/domains-regexp jb/external-domains) . jb/browse-url-external)))

;; No catch-all handler: unmatched URLs fall through to
;; browse-url-default-handlers (mailto:, man:, ...) and then to eww.
(setq browse-url-browser-function #'jb/browse-url-external
      browse-url-secondary-browser-function #'jb/browse-url-external)

;; Links clicked inside eww skip browse-url entirely unless they match
;; this regexp. Derive it from the handler table so the routing has one
;; source of truth. defcustom doesn't clobber a value set before eww loads.
(setq eww-use-browse-url
      (mapconcat #'identity
                 (cons "\\`mailto:" (mapcar #'car browse-url-handlers))
                 "\\|"))

;;; eww
(setq eww-search-prefix "https://searx.labrynth.org/search?q=")
(setq eww-download-directory (expand-file-name "~/Downloads/"))
(setq eww-auto-rename-buffer 'title)

(setq shr-width 100
      shr-max-width 120
      shr-indentation 4
      shr-use-fonts nil
      shr-max-image-size '(800 . 600)
      shr-image-animate t)

(use-package shr-tag-pre-highlight
  :ensure t
  :demand t
  :config
  (add-to-list 'shr-external-rendering-functions
               '(pre . shr-tag-pre-highlight)))

(defun jb/eww-download-image-at-point ()
  "Download image at point to `eww-download-directory'."
  (interactive)
  (let ((url (or (get-text-property (point) 'image-url)
                 (get-text-property (point) 'shr-url))))
    (unless url (user-error "No image at point"))
    (let* ((path (car (url-path-and-query (url-generic-parse-url url))))
           (dest (expand-file-name (file-name-nondirectory path)
                                   eww-download-directory)))
      (url-copy-file url dest t)
      (message "Saved: %s" dest))))

;; Stock bindings worth knowing:
;;   &          current page -> external browser
;;   C-u RET    link at point -> external browser
;;   M-RET      link at point -> new eww buffer
;;   R          eww-readable
(with-eval-after-load 'eww
  (define-key eww-mode-map (kbd "=") #'text-scale-increase)
  (define-key eww-mode-map (kbd "-") #'text-scale-decrease)
  (define-key eww-mode-map (kbd "0") #'text-scale-adjust)
  (define-key eww-mode-map (kbd "B") #'eww-back-url)
  (define-key eww-mode-map (kbd "F") #'eww-forward-url)
  (define-key eww-mode-map (kbd "a") #'eww-add-bookmark)
  (define-key eww-mode-map (kbd "U") #'shr-copy-url)
  (define-key eww-mode-map (kbd "D") #'jb/eww-download-image-at-point))

;;; Browser tabs via CDP — Chromium-family only
;; The port flag is passed when Emacs launches the first browser instance.
;; A browser started elsewhere (launcher, autostart) needs the flag there too.
(defun jb/browser-tabs ()
  "Return page tabs from the CDP endpoint."
  (unless (plist-get (jb/external-browser-get) :cdp)
    (user-error "External browser is not Chromium-family; no CDP"))
  (let ((raw (shell-command-to-string
              (format "curl -sf http://localhost:%d/json" jb/browser-debug-port))))
    (when (string-empty-p raw)
      (user-error "No CDP endpoint on :%d (browser started outside Emacs without the flag?)"
                  jb/browser-debug-port))
    (seq-filter (lambda (tab) (string= (alist-get 'type tab) "page"))
                (json-parse-string raw :array-type 'list :object-type 'alist))))

(defun jb/switch-browser-tab ()
  "Switch to a browser tab via CDP, then focus the browser."
  (interactive)
  (let* ((candidates (mapcar (lambda (tab)
                               (cons (format "%s  %s"
                                             (alist-get 'title tab)
                                             (alist-get 'url tab))
                                     (alist-get 'id tab)))
                             (jb/browser-tabs)))
         (choice (completing-read "Tab: " (mapcar #'car candidates) nil t))
         (id (cdr (assoc choice candidates))))
    (call-process "curl" nil nil nil "-s" "-X" "POST"
                  (format "http://localhost:%d/json/activate/%s"
                          jb/browser-debug-port id))
    (jb/focus-external-browser)))

;; jb/bookmarks-file, jb/org-heading-paths, jb/org-find-or-create-olp,
;; jb/bookmark-browser-tab: unchanged from your version — paste them here.

(provide 'browser)

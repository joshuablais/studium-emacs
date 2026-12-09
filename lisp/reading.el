;;; reading.el --- Description -*- lexical-binding: t; -*-

(use-package nov
  :ensure t
  :defer t
  :init
  (setq large-file-warning-threshold (* 50 1024 1024))
  (add-to-list 'auto-mode-alist '("\\.epub\\'" . nov-mode))
  :config
  ;; Double-check if bsdtar exists, otherwise fallback to standard unzip
  (let ((bsdtar (executable-find "bsdtar")))
    (if bsdtar
        (setq nov-unzip-program bsdtar
              nov-unzip-args '("-xC" directory "-f" filename))
      (setq nov-unzip-program (executable-find "unzip"))))

  (defun my-nov-setup ()
    (face-remap-add-relative 'variable-pitch
                             :family "ETBembo"
                             :height 1.4)
    (buffer-face-mode 1)
    (setq-local line-spacing 0.3)
    (setq-local olivetti-body-width 85)
    (visual-line-mode 1)
    (olivetti-mode 1))

  (add-hook 'nov-mode-hook #'my-nov-setup))

(use-package calibredb
  :ensure t
  :defer t
  :commands calibredb
  :config
  (setq calibredb-root-dir "~/Library"
        calibredb-db-dir (expand-file-name "metadata.db" calibredb-root-dir)
        calibredb-library-alist '(("~/Library"))
        calibredb-format-all-the-icons t)
  (with-eval-after-load 'calibredb
    (define-key calibredb-search-mode-map (kbd "RET") #'calibredb-find-file)
    (define-key calibredb-search-mode-map (kbd "?")   #'calibredb-dispatch)
    (define-key calibredb-search-mode-map (kbd "a")   #'calibredb-add)
    (define-key calibredb-search-mode-map (kbd "d")   #'calibredb-remove)
    (define-key calibredb-search-mode-map (kbd "j")   #'calibredb-next-entry)
    (define-key calibredb-search-mode-map (kbd "k")   #'calibredb-previous-entry)
    (define-key calibredb-search-mode-map (kbd "l")   #'calibredb-open-file-with-default-tool)
    (define-key calibredb-search-mode-map (kbd "s")   #'calibredb-set-metadata-dispatch)
    (define-key calibredb-search-mode-map (kbd "S")   #'calibredb-switch-library)
    (define-key calibredb-search-mode-map (kbd "q")   #'calibredb-search-quit)))

(use-package pdf-tools
  :ensure nil                        ; Nix: programs.emacs.extraPackages
  :magic ("%PDF" . pdf-view-mode)
  :init
  ;; Nix: pdf-tools is on load-path but its autoloads aren't loaded (elpaca
  ;; disables package.el activation). Harmless on Guix, which already loaded them.
  (load "pdf-tools-autoloads" t t)
  ;; Nix: use the server built next to the Elisp. Only override when found,
  ;; so Guix's patched default (…/bin/epdfinfo) still applies there.
  (when-let ((epdfinfo (locate-file "epdfinfo" load-path nil 'executable)))
    (setq pdf-info-epdfinfo-program epdfinfo))
  :custom
  (pdf-view-display-size 'fit-page)
  (pdf-view-midnight-colors '("#d4c9a8" . "#1c1c1c"))
  (pdf-annot-activate-created-annotations t)
  :hook (pdf-view-mode . my/pdf-view-setup)
  :bind (:map pdf-view-mode-map
              ("=" . pdf-view-fit-page-to-window)
              ("s" . pdf-view-fit-width-to-window)
              ("m" . pdf-view-set-slice-from-bounding-box)
              ("M" . pdf-view-reset-slice)
              ("i" . pdf-view-midnight-minor-mode)
              ("/" . isearch-forward))
  :config
  (pdf-tools-install :no-query))

(defun my/pdf-view-setup ()
  (pdf-view-midnight-minor-mode 0)
  (setq-local mode-line-format nil))

(use-package saveplace-pdf-view
  :ensure t
  :defer t
  :after pdf-tools
  :config
  (save-place-mode 1))

(provide 'reading)

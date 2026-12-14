;;; grammars.el --- treesit, eglot, snippets, lsp -*- lexical-binding: t; -*-
;; TREESIT
(use-package treesit
  :ensure nil
  :init
  ;; Grammars come from the Nix wrapper (treesit-extra-load-path).
  ;; Never compile at runtime.
  (setq treesit-auto-install-grammar 'never)
  (setq major-mode-remap-alist
        '((go-mode         . go-ts-mode)
          (python-mode     . python-ts-mode)
          (javascript-mode . js-ts-mode)
          (css-mode        . css-ts-mode)
          (html-mode       . html-ts-mode)
          (nix-mode        . nix-ts-mode)
          (terraform-mode  . terraform-ts-mode)
          (c-mode          . c-ts-mode))))

(dolist (dir (list (expand-file-name "~/.guix-home/profile/lib/tree-sitter/")
                   (expand-file-name "~/.local/share/emacs/treesit/")))
  (when (file-directory-p dir)
    (add-to-list 'treesit-extra-load-path dir)))

(dolist (entry '(("\\.go\\'"     . go-ts-mode)
                 ("go\\.mod\\'"  . go-mod-ts-mode)
                 ("go\\.sum\\'"  . go-mod-ts-mode)
                 ("\\.c\\'"      . c-ts-mode)
                 ("\\.h\\'"      . c-ts-mode)))
  (add-to-list 'auto-mode-alist entry))

(use-package zig-mode
  :ensure t
  :mode "\\.zig\\'")

(use-package templ-ts-mode
  :ensure (:host github :repo "joshuablais/templ-ts-mode"
                 :branch "emacs-31-compat")
  :mode "\\.templ\\'"
  :custom
  (templ-ts-mode-grammar-install nil))   ; Nix provides the grammar

(use-package templ-ts-web-mode
  :ensure (:host github :repo "ekenberg/templ-ts-web-mode"
                 :files ("templ-ts-web-mode.el"))   ; skip byte-compiling the test suite
  :after templ-ts-mode
  :hook (templ-ts-mode . templ-ts-web-mode))

(use-package nix-ts-mode
  :mode "\\.nix\\'")

(use-package terraform-mode
  :ensure t
  :mode ("\\.tf\\'" "\\.tfvars\\'")
  :hook (terraform-mode . eglot-ensure))

(use-package just-ts-mode
  :ensure t
  :mode "[Jj]ustfile\\'")

;; YASNIPPET
(use-package yasnippet
  :ensure t
  :hook ((prog-mode text-mode) . yas-minor-mode)
  :init
  ;; :init, not :config. yasnippet-snippets appends its own dir after
  ;; yasnippet loads; a setq in :config could run after that and wipe it.
  (setq yas-snippet-dirs '("~/.config/emacs/snippets")
        yas-verbosity 0)
  :config
  (yas-reload-all))

(use-package yasnippet-snippets
  :ensure t
  :after yasnippet)

(use-package yasnippet-capf
  :ensure t
  :custom
  (yasnippet-capf-lookup-by 'key))

(add-hook 'org-mode-hook
          (lambda ()
            (setq-local completion-at-point-functions
                        (list #'yasnippet-capf
                              #'cape-dabbrev
                              #'cape-file
                              #'pcomplete-completions-at-point
                              #'ispell-completion-at-point))))

;; See go-mode snippets
(add-hook 'go-ts-mode-hook #'(lambda () (yas-activate-extra-mode 'go-mode)))

;; EGLOT
(use-package eglot
  :ensure nil
  :hook ((go-ts-mode     . eglot-ensure)
         (python-ts-mode . eglot-ensure)
         (js-ts-mode     . eglot-ensure)
         (css-ts-mode    . eglot-ensure)
         (html-ts-mode   . eglot-ensure)
         (c-ts-mode      . eglot-ensure)
         (nix-ts-mode    . eglot-ensure)
         (just-ts-mode    . eglot-ensure)
         ;; (scheme-mode    . eglot-ensure)
         (templ-ts-mode  . eglot-ensure)
         (terraform-ts-mode . eglot-ensure)
         (zig-mode       . eglot-ensure))
  :custom
  (eglot-autoshutdown t)
  (eglot-events-buffer-config '(:size 0 :format short))
  (eglot-sync-connect nil)
  (eglot-extend-to-xref t)
  :config
  (add-to-list 'eglot-server-programs
               '(templ-ts-mode . ("templ" "lsp")))
  ;; (add-to-list 'eglot-server-programs
  ;;              '(scheme-mode . ("guile-lsp-server")))
  )

;; ELDOC BOX
(use-package eldoc-box
  :ensure t
  :hook (eglot-managed-mode . eldoc-box-hover-at-point-mode)
  :custom
  (eldoc-echo-area-use-multiline-p nil) ; suppress echo area, box only
  (eldoc-box-max-pixel-width        400)
  (eldoc-box-max-pixel-height       300)
  (eldoc-box-only-multi-line        t)
  (eldoc-box-cleanup-interval       0.5)
  (eldoc-box-fringe-use-same-bg     t))

;; CAPF WIRING
;; eglot nukes completion-at-point-functions when it starts.
;; This hook fires after eglot takes over and rebuilds the list.
;;
;; cape-capf-super merges eglot + yasnippet into one unified candidate
;; list so they compete on equal footing in the popup.
;; cape-file and cape-dabbrev stay separate — they're fallbacks with
;; different trigger semantics and shouldn't pollute LSP results.
(defun my/eglot-capf ()
  "Rebuild capf stack after eglot activates."
  (setq-local completion-at-point-functions
              (list (cape-capf-super #'eglot-completion-at-point
                                     #'yasnippet-capf)
                    #'cape-file
                    #'cape-dabbrev)))

(add-hook 'eglot-managed-mode-hook #'my/eglot-capf)

;; KIND-ICON
(use-package kind-icon
  :ensure t
  :after corfu
  :custom
  (kind-icon-default-face 'corfu-default)
  :config
  (add-to-list 'corfu-margin-formatters #'kind-icon-margin-formatter))

(provide 'grammars)
;;; grammars.el ends here

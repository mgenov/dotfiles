;; -*- lexical-binding: t; -*-
(require 'package)
;; Appended rather than set, so the default GNU and NonGNU archives stay
;; available: some MELPA packages depend on packages that exist only there.
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(package-initialize)

;; Emacs 31 warns about every Lisp file that lacks a lexical-binding cookie.
;; Older packages such as gruber-darker-theme have none and still work, so the
;; warning only adds noise at startup.
(setq warning-inhibit-types '((files missing-lexbind-cookie)))

;; Packages are compiled to native code in the background after installation,
;; and the compiler's warnings about a package's own code are not actionable
;; here. They still go to the *Async-native-compile-log* buffer.
(setq native-comp-async-report-warnings-errors 'silent)

;; A GUI Emacs started from the Dock or a hotkey inherits the bare system PATH,
;; not the one the login shell builds, so tools installed through nvm or
;; Homebrew are invisible to it. This copies PATH from the shell at startup.
(use-package exec-path-from-shell
  :ensure t
  :if (display-graphic-p)
  :config (exec-path-from-shell-initialize))

;; Magit-style interface for Jujutsu. It is not in any package archive, so it
;; is built from its Git repository; its dependencies (magit, transient) still
;; come from the archives.
(use-package majutsu
  :vc (:url "https://github.com/0WD0/majutsu" :rev :newest)
  :bind ("C-x j" . majutsu))

(with-eval-after-load 'majutsu-log
  ;; Keep stack views interactive, with the same revsets as jj stack/stacks.
  (defun my/majutsu-show-revset (revset)
    (setq-local majutsu-buffer-log-args (list (concat "--revision=" revset))
                majutsu-buffer-log-filesets nil)
    (majutsu-refresh-buffer))

  (keymap-set majutsu-log-mode-map "j t"
              (lambda () (interactive) (majutsu-run-jj "tug")))
  (keymap-set majutsu-log-mode-map "j s"
              (lambda () (interactive)
                (my/majutsu-show-revset "reachable(@, mutable())")))
  (keymap-set majutsu-log-mode-map "j S"
              (lambda () (interactive)
                (my/majutsu-show-revset "heads(mine() & mutable())")))
  (keymap-set majutsu-log-mode-map "j f"
              (lambda (description)
                (interactive "Feature description: ")
                (when (string-blank-p description)
                  (user-error "Enter a feature description"))
                (majutsu-run-jj "feature" "-m" description))))

(tool-bar-mode 0)
(menu-bar-mode 0)
(scroll-bar-mode 0)

(ido-mode 1)
(ido-everywhere 1)
(setq ido-enable-flex-matching t)

;; No title bar. The rounded variant keeps the frame an ordinary macOS window,
;; which a tiling window manager can still place and resize.
(add-to-list 'default-frame-alist '(undecorated-round . t))

;; Same family as the terminal. The size is picked so a full-height frame shows
;; about as many lines as Neovim does there.
(add-to-list 'default-frame-alist '(font . "JetBrains Mono-14"))

;; Relative numbers make the count for a prefix argument readable off the
;; margin (e.g. M-7 C-n). Limited to code and text buffers so that dired,
;; compilation and the jj log stay clean.
(setq display-line-numbers-type 'relative)
(add-hook 'prog-mode-hook #'display-line-numbers-mode)
(add-hook 'text-mode-hook #'display-line-numbers-mode)
;; Several cursors at once. With an active region `C->' adds a cursor at the
;; next occurrence of the selected text; without one it adds a cursor on the
;; next line.
(use-package multiple-cursors
  :ensure t
  :bind (("C-S-c C-S-c" . mc/edit-lines)
         ("C->"         . mc/mark-next-like-this)
         ("C-<"         . mc/mark-previous-like-this)
         ("C-c C-<"     . mc/mark-all-like-this)
         ("C-\""        . mc/skip-to-next-like-this)
         ("C-:"         . mc/skip-to-previous-like-this)))

;; Moves the current line, or the selected lines, up and down.
(use-package move-text
  :ensure t
  :bind (("M-p" . move-text-up)
         ("M-n" . move-text-down)))

;; Major modes for the languages of the main projects. These give highlighting
;; and indentation only; a language server is started by hand with `M-x eglot'.
(use-package markdown-mode :ensure t)
(use-package kotlin-mode :ensure t)
(use-package bazel :ensure t)
(use-package go-mode
  :ensure t
  ;; `gofmt-before-save' is a no-op outside Go buffers.
  :hook (before-save . gofmt-before-save))

(global-set-key (kbd "C-,") #'duplicate-line)
(global-set-key (kbd "C-c i m") #'imenu)

;; Version control already keeps history, so the `name~' copies only clutter
;; project directories.
(setq make-backup-files nil)

;; Buffer-local and limited to code: in Markdown two trailing spaces are a
;; line break and must survive a save.
(add-hook 'prog-mode-hook
          (lambda ()
            (add-hook 'before-save-hook #'delete-trailing-whitespace nil t)))

(defun my/tutor ()
  "Open a throwaway copy of the practice file for this configuration.
The copy is not tied to a file, so the exercises can be edited freely
and the original stays intact for the next run."
  (interactive)
  (let ((buffer (generate-new-buffer "*tutor*")))
    (with-current-buffer buffer
      (insert-file-contents (locate-user-emacs-file "tutor.txt"))
      (text-mode))
    (switch-to-buffer buffer)))

;; Shows completion candidates in a popup at the cursor that narrows as you
;; type, instead of the static *Completions* window. It stays manual
;; (`corfu-auto' is off): it appears only when a completion is requested, as
;; agent-shell does after `@' and `/', or with C-M-i elsewhere.
(use-package corfu
  :ensure t
  :config (global-corfu-mode))

;; agent-shell draws inline code and code blocks with Org faces that inherit
;; `shadow', which gruber-darker makes almost as dark as the background.
(with-eval-after-load 'agent-shell-markdown
  (set-face-attribute 'agent-shell-markdown-inline-code nil
                      :inherit 'font-lock-constant-face)
  (set-face-attribute 'agent-shell-markdown-source-block nil
                      :inherit 'default))

(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(custom-enabled-themes '(gruber-darker))
 '(custom-safe-themes
   '("c34b1cd863f5249bfc3b86e0454368f9bb8d97ea0c5b760939933eee56ed4175"
     "e13beeb34b932f309fb2c360a04a460821ca99fe58f69e65557d6c1b10ba18c7"
     default))
 '(package-selected-packages '(## agent-shell gruber-darker-theme zig-mode))
 '(package-vc-selected-packages '((majutsu :url "https://github.com/0WD0/majutsu"))))
(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 )

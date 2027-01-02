;; -*- lexical-binding: t; -*-

;;; Startup and packages

;; Keep Customize and package.el writes out of the symlinked init.el.
(setq custom-file (locate-user-emacs-file "custom.el"))
(load custom-file 'noerror 'nomessage)

(require 'package)
(add-to-list 'package-archives '("melpa" . "https://melpa.org/packages/") t)
(package-initialize)

;; Keep third-party package warnings out of startup. Native compiler logs
;; remain available in *Async-native-compile-log*.
(setq warning-inhibit-types '((files missing-lexbind-cookie)))
(setq native-comp-async-report-warnings-errors 'silent)

;;; Appearance

(scroll-bar-mode 0)
(tool-bar-mode 0)
(menu-bar-mode 0)
(tooltip-mode 0)
(tab-bar-mode 0)

;; The theme file provides a theme, not a feature for require.
(use-package gruber-darker-theme
  :ensure t
  :defer t
  :init (load-theme 'gruber-darker t))

;; Keep the frame tileable by the macOS window manager.
(add-to-list 'default-frame-alist '(undecorated-round . t))
(set-face-attribute 'default nil :height 150 :font "JetBrainsMono Nerd Font")

;; Relative line numbers for code and text only.
(setq display-line-numbers-type 'relative)
(add-hook 'prog-mode-hook #'display-line-numbers-mode)
(add-hook 'text-mode-hook #'display-line-numbers-mode)

;;; Editing and saving

(setq make-backup-files nil)

;; Preserve Markdown line breaks by trimming whitespace only in code.
(add-hook 'prog-mode-hook
          (lambda ()
            (add-hook 'before-save-hook #'delete-trailing-whitespace nil t)))

(global-set-key (kbd "C-,") #'duplicate-line)
(global-set-key (kbd "C-c i m") #'imenu)

;; C-> selects the next match or adds a cursor on the next line.
(use-package multiple-cursors
  :ensure t
  :bind (("C-S-c C-S-c" . mc/edit-lines)
         ("C->"         . mc/mark-next-like-this)
         ("C-<"         . mc/mark-previous-like-this)
         ("C-c C-<"     . mc/mark-all-like-this)
         ("C-\""        . mc/skip-to-next-like-this)
         ("C-:"         . mc/skip-to-previous-like-this)))

(use-package move-text
  :ensure t
  :bind (("M-p" . move-text-up)
         ("M-n" . move-text-down)))

;;; Completion and search

(use-package vertico
  :ensure t
  :config (vertico-mode 1))

(use-package orderless
  :ensure t
  :config
  (setq completion-styles '(orderless basic)
        completion-category-defaults nil
        completion-category-overrides '((file (styles basic partial-completion orderless)))))

(use-package marginalia
  :ensure t
  :config (marginalia-mode 1))

(use-package consult
  :ensure t
  :demand t
  :bind (("M-s l" . consult-line)
         ("M-s r" . consult-ripgrep)
         ("M-y"   . consult-yank-pop)))

;; Manual completion at point with C-M-i, also used by agent-shell.
(use-package corfu
  :ensure t
  :config (global-corfu-mode))

;;; Projects and buffers

(defun my/switch-buffer (all)
  "Switch within the project, or across projects with a prefix argument."
  (interactive "P")
  ;; Match project identity so gridhelm does not include its nested zppc project.
  (let* ((project (and (not all) (project-current)))
         (buffers (when project
                    (seq-filter (lambda (buffer)
                                  (with-current-buffer buffer (equal project (project-current))))
                                (project-buffers project))))
         (consult-buffer-list-function
          (if project (lambda () (copy-sequence buffers)) #'buffer-list)))
    (consult-buffer '(consult-source-buffer))))

(keymap-global-set "C-x b" #'my/switch-buffer)

(defun my/compilation-buffer-name (mode)
  (if-let* ((project (project-current)))
      (format "*%s: %s*" (downcase mode) (project-name project))
    (format "*%s*" (downcase mode))))

(with-eval-after-load 'project
  ;; Recognize gridhelm/zppc independently of the enclosing repository.
  (add-to-list 'project-vc-extra-root-markers "build.zig")
  (keymap-set project-prefix-map "g" #'consult-ripgrep)
  (setq project-switch-use-entire-map t
        project-compilation-buffer-name-function #'my/compilation-buffer-name))

;;; Languages

;; Start a language server on demand with M-x eglot.
(use-package markdown-mode :ensure t)
(use-package kotlin-mode :ensure t)
(use-package bazel :ensure t)
(use-package zig-mode :ensure t :defer t)

(use-package go-mode
  :ensure t
  ;; `gofmt-before-save' is a no-op outside Go buffers.
  :hook (before-save . gofmt-before-save))

;;; Build and test (Bazel, Go, Zig)

(defvar-local my/build-root nil)
(defvar-local my/build-command nil)
(defvar-local my/test-command nil)

(defun my/compile (command edit)
  (require 'compile)
  (let ((default-directory my/build-root)
        (compilation-buffer-name-function #'my/compilation-buffer-name))
    (compile (if edit (read-shell-command "Compile: " command) command))))

(define-minor-mode my/build-mode
  "Build or test the current package.  With C-u, edit the command first."
  :keymap (define-keymap
            "C-c C-b" (lambda () (interactive)
                        (my/compile my/build-command current-prefix-arg))
            "C-c C-t" (lambda () (interactive)
                        (my/compile my/test-command current-prefix-arg))))

(defun my/bazel-package-target (dir root)
  "Return the nearest Bazel package's :all target, scoped to ROOT."
  ;; Avoid falling back to //:all inside unrelated subprojects.
  (let* ((pkg (locate-dominating-file
               dir (lambda (path)
                     (or (file-exists-p (expand-file-name "BUILD.bazel" path))
                         (file-exists-p (expand-file-name "BUILD" path))))))
         (path (and pkg (expand-file-name pkg))))
    (cond
     ((equal dir root) "//:all")
     ((and path (string-prefix-p root path) (not (equal path root)))
      (concat "//" (shell-quote-argument (directory-file-name (file-relative-name path root)))
              ":all")))))

(defun my/setup-build ()
  (let ((dir (expand-file-name default-directory))
        (mono (expand-file-name "~/work/monorepo/"))
        (grid (expand-file-name "~/work/gridhelm/"))
        (zig (expand-file-name "~/work/gridhelm/zppc/")))
    (cond
     ((string-prefix-p zig dir)
      (setq-local my/build-root zig
                  my/build-command "zig build"
                  my/test-command "zig build test"))
     ((string-prefix-p mono dir)
      (when (derived-mode-p 'go-mode 'go-ts-mode)
        (setq-local process-environment (copy-sequence process-environment))
        (setenv "GOPACKAGESDRIVER" (expand-file-name "tools/gopackagesdriver.sh" mono)))
      (when-let* ((target (my/bazel-package-target dir mono)))
        (setq-local my/build-root mono
                    my/build-command (concat "bazel build " target)
                    my/test-command (concat "bazel test " target))))
     ((and (string-prefix-p grid dir) (derived-mode-p 'go-mode 'go-ts-mode))
      ;; Discard the executable for main packages to avoid writing into the tree.
      (setq-local my/build-root dir
                  my/build-command "go build -o /dev/null ."
                  my/test-command "go test .")))
    (when my/build-root (my/build-mode 1))))

(add-hook 'prog-mode-hook #'my/setup-build)

;;; Jujutsu (Majutsu)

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
                (interactive "sFeature description: ")
                (when (string-blank-p description)
                  (user-error "Enter a feature description"))
                (majutsu-run-jj "feature" "-m" description))))

;;; AI agents (agent-shell)

(use-package agent-shell
  :ensure t
  :commands (agent-shell agent-shell-new-shell))

;; agent-shell draws inline code and code blocks with Org faces that inherit
;; `shadow', which gruber-darker makes almost as dark as the background.
(with-eval-after-load 'agent-shell-markdown
  (set-face-attribute 'agent-shell-markdown-inline-code nil
                      :inherit 'font-lock-constant-face)
  (set-face-attribute 'agent-shell-markdown-source-block nil
                      :inherit 'default))

(defun my/agent-toggle ()
  "Toggle this project's agent without falling back to another project."
  (interactive)
  (require 'agent-shell)
  (unless (agent-shell-project-buffers)
    (user-error "No agent here yet. Start one with C-c a a"))
  (agent-shell-toggle))

(defun my/agent-switch ()
  "Choose an open agent from any project."
  (interactive)
  (require 'agent-shell)
  (call-interactively #'agent-shell-switch-buffer))

(keymap-global-set "C-c a"
                   (define-keymap
                     "a" #'agent-shell
                     "t" #'my/agent-toggle
                     "b" #'my/agent-switch
                     "n" #'agent-shell-new-shell))

;;; Markdown notes

;; The installed init.el can be a symlink into the dotfiles checkout.
(load (expand-file-name "my-notes.el"
                        (file-name-directory (file-truename (or load-file-name buffer-file-name))))
      nil t)

;;; Practice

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

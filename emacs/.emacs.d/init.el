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

;; Magit-style interface for Jujutsu. It is not in any package archive, so it
;; is built from its Git repository; its dependencies (magit, transient) still
;; come from the archives.
(use-package majutsu
  :vc (:url "https://github.com/0WD0/majutsu" :rev :newest))

(tool-bar-mode 0)
(menu-bar-mode 0)
(scroll-bar-mode 0)

;; No title bar. The rounded variant keeps the frame an ordinary macOS window,
;; which a tiling window manager can still place and resize.
(add-to-list 'default-frame-alist '(undecorated-round . t))

;; Same family as the terminal. The size is picked so a full-height frame shows
;; about as many lines as Neovim does there.
(add-to-list 'default-frame-alist '(font . "JetBrains Mono-15"))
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
 '(package-selected-packages '(## gruber-darker-theme zig-mode)))
(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 )



















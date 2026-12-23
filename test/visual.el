;;; visual.el --- Isolated overview for test/visual.sh -*- lexical-binding: t; -*-

;; SPDX-License-Identifier: GPL-3.0-or-later

(require 'herdrel)
(require 'server)

(setq inhibit-startup-screen t
      server-name (or (getenv "HERDREL_VISUAL_SOCKET") (error "Run via test/visual.sh"))
      herdrel--state (herdrel-state-create)
      herdrel-agents-section-spacing t
      herdrel-agents-columns '(pin name cwd-name address status-duration status))
(menu-bar-mode -1)
(when (display-graphic-p)
  (tool-bar-mode -1)
  (scroll-bar-mode -1)
  (modify-frame-parameters nil '((undecorated . t) (name . "Herdrel visual test")))
  (load-theme 'modus-operandi t)
  (set-face-attribute 'default nil :family "Menlo" :height 150)
  (set-face-attribute 'variable-pitch nil :family "SF Pro Display" :height 160)
  (set-face-attribute 'herdrel-agents-default nil :inherit 'variable-pitch)
  (set-face-attribute 'header-line nil :inherit 'variable-pitch)
  (set-frame-size nil 120 22))

;; Empty names, a pinned parent, a child and a question with a message
;; deliberately exercise the distinction between rows and annotations.
(cl-loop for (address name dir hours report extra) in
         '(("t1" nil "editor-rename" 20 (:state "working") (:title "Add custom fonts to Agents" :labels (:herdr.pinned "1")))
           ("t2" "file-coordination" "editor" 1 (:state "working") (:parent "t1"))
           ("t3" nil "time-zone" 16 (:state "blocked" :kind "question"
                                    :msg "Waiting for your answer")
            (:title "Update time zone handling"))
           ("t4" "Update changelog" "release" 11 (:state "done") (:turn 1 :labels (:herdr.seen "0")))
           ("t5" "Profile event delivery" "runtime" 2 (:state "working"))
           ("t6" "Review keyboard shortcuts" "dashboard" 1 (:state "idle")))
         do (puthash address
                     (append (list :address address :state "live" :name name
                                   :cwd (concat "/src/" dir)
                                   :status (append '(:app "Codex") report)
                                   :status_ms (* 1000 (- (float-time) (* hours 3600))))
                             extra)
                     (herdrel-state-terminals herdrel--state))
         collect address into order
         finally (setf (herdrel-state-order herdrel--state) order))

(defun herdrel-visual-ready (width address child)
  "Check WIDTH, selected ADDRESS and CHILD visibility after redisplay."
  (with-selected-window (get-buffer-window "*herdrel-agents*")
    (redisplay t)
    (and (= (frame-width) width)
         (= herdrel-agents--last-width (1- (window-body-width)))
         (equal (herdrel-terminal-at-point) address)
         (eq child (and (herdrel-agents--find-prop 'herdrel-address "t2") t))
         (equal (get-char-property (herdrel-agents--find-prop 'herdrel-address "t3")
                                   'herdrel-message)
                "Waiting for your answer"))))

(defun herdrel-visual-start ()
  "Show fixtures with normal overview bindings, without connecting to Core."
  (pop-to-buffer "*herdrel-agents*")
  (delete-other-windows)
  (herdrel-agents-mode)
  (setq-local mode-line-format nil cursor-type nil)
  (herdrel-agents--render)
  (goto-char (herdrel-agents--find-prop 'herdrel-address "t3"))
  (set-window-start nil (point-min))
  (message nil)
  (server-start))

(add-hook 'emacs-startup-hook #'herdrel-visual-start)

;;; visual.el ends here

;;; playerctl.el --- Control your music player (e.g. Spotify) with playerctl  -*- lexical-binding: t; -*-
;;
;; Author: Thomas Luquet <thomas@luquet.net>
;; Keywords: multimedia, playerctl, music
;; URL: https://github.com/thomasluquet/playerctl.el
;; Version: 0.0.2
;;
;; This program is free software; you can redistribute it and/or modify
;; it under the terms of the GNU General Public License as published by
;; the Free Software Foundation, either version 3 of the License, or
;; (at your option) any later version.
;; This file is distributed in the hope that it will be useful,
;; but WITHOUT ANY WARRANTY; without even the implied warranty of
;; MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
;; GNU General Public License for more details.
;; You should have received a copy of the GNU General Public License
;; along with this program.  If not, see <http://www.gnu.org/licenses/>.

;;
;;; Commentary:
;; Play music with Spotify, vlc, audacious, bmp, xmms2, and others
;; music player with playerctl: <https://github.com/acrisci/playerctl>
;;
;;; Usage:
;; (require 'playerctl) ; unless installed from a package
;; (define-key global-map (kbd "C-c C-SPC") 'playerctl-play-pause-song)
;; (define-key global-map (kbd "C-c C-n") 'playerctl-next-song)
;;
;;; Code:

(defcustom playerctl-seek-seconds 10
  "Number of seconds to seek forward/backward."
  :type 'integer
  :group 'multimedia)

(defcustom playerctl-mode-line-format "{{ status }}: {{ artist }} - {{ title }}"
  "Playerctl --format template shown by `playerctl-mode-line-mode'."
  :type 'string
  :group 'multimedia)

(defun playerctl--check ()
  "Signal a `user-error' if the playerctl executable is missing."
  (unless (executable-find "playerctl")
    (user-error "playerctl not found in PATH, install it: https://github.com/altdesktop/playerctl")))

(defun playerctl--command (cmd msg)
  (playerctl--check)
  (let ((proc (start-process "playerctl.el" "*playerctl*" "playerctl" cmd)))
    (if (equal cmd "status")
        (set-process-filter proc (lambda
                                  (_proc line)
                                  (message "Status : %s" line)))
      (message msg))))

(defun playerctl--command-with-arg (cmd arg msg)
  (playerctl--check)
  (let ((proc (start-process "playerctl.el" "*playerctl*" "playerctl" cmd arg)))
    (cond
     ((equal cmd "status")
      (set-process-filter proc (lambda
                                (_proc line)
                                (message "Status : %s" line))))
     ((equal cmd "metadata")
      (set-process-filter proc (lambda
                                (_proc line)
                                (message "%s" (string-trim line)))))
     (t (message msg)))))

;;;###autoload
(defun playerctl-play-pause-song()
  "Play or pause the song."
  (interactive)
  (playerctl--command "play-pause" "Play or pause the current song"))

;;;###autoload
(defun playerctl-next-song()
  "Change the song to the next one."
  (interactive)
  (playerctl--command "next" "Next song"))

;;;###autoload
(defun playerctl-previous-song()
  "Change the song to the last one."
  (interactive)
  (playerctl--command "previous" "Previous song"))

;;;###autoload
(defun playerctl-stop-song()
  "Stop song."
  (interactive)
  (playerctl--command "stop" "Stop music"))

;;;###autoload
(defun playerctl-status()
  "Get status of playerctl."
  (interactive)
  (playerctl--command "status" "status"))

;;;###autoload
(defun playerctl-volume-up()
  "Turn the volume by 0.1 up."
  (interactive)
  (playerctl--command-with-arg "volume" "0.1+" "Volume up!"))

;;;###autoload
(defun playerctl-volume-down()
  "Turn the volume by 0.1 down."
  (interactive)
  (playerctl--command-with-arg "volume" "0.1-" "Volume down!"))

;;;###autoload
(defun playerctl-seek-forward()
  "Seek forward `playerctl-seek-seconds' seconds."
  (interactive)
  (playerctl--command-with-arg
   "position" (format "%d+" playerctl-seek-seconds) "Seek forward"))

;;;###autoload
(defun playerctl-seek-backward()
  "Seek backward `playerctl-seek-seconds' seconds."
  (interactive)
  (playerctl--command-with-arg
   "position" (format "%d-" playerctl-seek-seconds) "Seek backward"))

;;;###autoload
(defun playerctl-metadata ()
  "Get metadata from playerctl player."
  (interactive)
  (playerctl--command-with-arg
   "metadata" "--format={{ playerName }} {{ lc(status) }}: {{ artist }} - {{ album }} - {{ title }}" ""))

(defvar playerctl--mode-line-string ""
  "Text shown in the mode line by `playerctl-mode-line-mode'.")

(defvar playerctl--mode-line-process nil
  "The `playerctl --follow metadata' process feeding the mode line.")

(defun playerctl--mode-line-filter (_proc output)
  "Show the last complete line of OUTPUT in the mode line."
  ;; shortcut: assumes each chunk holds whole lines, fine for these short lines.
  (let ((lines (split-string output "\n")))
    (when (cdr lines)
      (let ((line (string-trim (nth (- (length lines) 2) lines))))
        (setq playerctl--mode-line-string (if (string-empty-p line) "" (concat " " line)))
        (force-mode-line-update t)))))

;;;###autoload
(define-minor-mode playerctl-mode-line-mode
  "Show player status, artist and title in the mode line."
  :global t
  :group 'multimedia
  (when (process-live-p playerctl--mode-line-process)
    (delete-process playerctl--mode-line-process))
  (setq playerctl--mode-line-string ""
        global-mode-string (delq 'playerctl--mode-line-string global-mode-string))
  (when playerctl-mode-line-mode
    (setq playerctl-mode-line-mode nil) ; stays off if playerctl is missing
    (playerctl--check)
    (setq playerctl-mode-line-mode t)
    (setq playerctl--mode-line-process
          (make-process :name "playerctl-mode-line"
                        :command (list "playerctl" "--follow" "metadata"
                                       "--format" playerctl-mode-line-format)
                        :noquery t
                        :filter #'playerctl--mode-line-filter
                        :sentinel (lambda (_proc _event)
                                    (setq playerctl--mode-line-string "")
                                    (force-mode-line-update t))))
    ;; A list starting with a symbol is read as a conditional, so keep "" first (like time.el).
    (or global-mode-string (setq global-mode-string '("")))
    (add-to-list 'global-mode-string 'playerctl--mode-line-string t))
  (force-mode-line-update t))

(provide 'playerctl)
;;; playerctl.el ends here

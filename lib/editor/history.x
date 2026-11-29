; # x-lib-editor -- what an editor is made of
;
; ## lib/editor/history.x -- the lines typed before, by kind, kept in a file
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A history is a list for each kind of line, newest first, KEEP of each.
; Its file holds a line a time, KIND TEXT: read when an application starts,
; a line added as each is entered.  An application's file is
; $XDG_STATE_HOME/x/NAME-history, else ~/.local/state/x/NAME-history.

(module editor/history)

(import x/sys/file)
(import x/core/doors str->sym)

; The file of the application NAME, or nil where there is no home.
(def history-file
  (fn (_ name)
    (def state (Sys getenv "XDG_STATE_HOME"))
    (def home (Sys getenv "HOME"))
    (def tail (Str8 append "/x/" name "-history"))
    (match ((if (null? state) #f (not (str=? state ""))) (Str8 append state tail))
           ((null? home) ())
           (#t (Str8 append home "/.local/state" tail)))))

; The lines of KIND in the kinds H, newest first.
(def %hs-of
  (fn (_ h kind)
    ((fn (_ e) (if (null? e) () (rest e))) (List find (fn (_ x) (eq? (first x) kind)) h))))

; H with the lines of KIND made LINES, KEEP of them.
(def %hs-put
  (fn (_ h keep kind lines)
    (pair (pair kind (List take keep lines)) (List filter (fn (_ x) (not (eq? (first x) kind))) h))))

; H with LINE of the file taken in: TEXT newest of KIND, an older copy
; dropped.  A line not of the form KIND TEXT is passed over.
(def %hs-line
  (fn (_ keep h line)
    (def sp (Str8 index-of " " line))
    (if (if (null? sp) #t (= sp 0)) h
      ((fn (_ kind text)
         (%hs-put h keep kind (pair text (List filter (fn (_ t) (not (str=? t text))) (%hs-of h kind)))))
       (str->sym (Str8 sub 0 sp line)) (Str8 sub (+ sp 1) (- (Str8 length line) (+ sp 1)) line)))))

; The kinds read from PATH, nil for a file there is not.
(def %hs-read
  (fn (_ path keep)
    (if (if (null? path) #t (not (File exists? path))) ()
      (List fold (fn (_ h line) (%hs-line keep h line)) () (guard (_ ()) (File read-lines path))))))

; DIR and the directories above it made, where they are not.
(def %hs-mkdirs
  (fn (self dir)
    (unless (if (str=? dir "") #t (File exists? dir))
      (do ((fn (_ cut) (unless (null? cut) (self (Str8 sub 0 cut dir)))) (Str8 last-index-of "/" dir))
          (File mkdir dir)))))

; TEXT of KIND added to the file at PATH, its directory made first, the
; file read and written by its owner only; a file that cannot be written
; is let be.
(def %hs-append
  (fn (_ path kind text)
    (unless (if (null? path) #t (str=? (Str8 trim text) ""))
      (guard (_ ())
        (do (%hs-mkdirs (Str8 sub 0 (Str8 last-index-of "/" path) path))
            ((fn (_ fd line)
               (when (< -1 fd) (do (File write fd line (Str8 length line)) (File close fd))))
             (File open path (list (lit wronly) (lit creat) (lit append)) 384)
             (Str8 append (symbol->str kind) " " (Str8 replace "\n" " " text) "\n")))))))

(def-class History ()
  (doc "The lines typed before, a list for each kind, newest first, kept in a file a line a time."
    (note "The file is read once, by make; add! appends to it. A file that cannot be read or written is let be.")
    (example "(let ((h (History make () 2))) (h put! 'cmd (list \"c\" \"b\" \"a\")) (h of 'cmd))" "(\"c\" \"b\")")
    (see of) (see add!) (see file))

  path    ; the file, or nil for none
  keep    ; the lines kept of each kind
  kinds   ; ((KIND LINE ...) ...), each kind's lines newest first

  (static
    (method make (self (param path ANY "The file, or nil for a history kept in memory")
                       (param keep INTEGER "The lines kept of each kind"))
      (doc "The history in PATH, each kind's newest KEEP lines; empty when there is no such file."
        (returns History "New history")
        (example "(null? ((History make () 10) of 'cmd))" "#t"))
      (new-from self (list 'path path 'keep keep 'kinds (%hs-read path keep))))

    (method file (self (param name STRING "The application's name"))
      (doc "The file NAME's history is kept in: $XDG_STATE_HOME/x/NAME-history, else ~/.local/state/x/NAME-history; nil where there is no home."
        (returns ANY "A path, or nil"))
      (history-file name)))

  (method path (self)
    (doc "The file, or nil." (returns ANY "A path, or nil"))
    (field 'path))

  (method of (self (param kind SYMBOL "A kind of line"))
    (doc "The lines of KIND, newest first."
      (returns LIST "Lines")
      (example "(null? ((History make () 10) of 'cmd))" "#t"))
    (%hs-of (field 'kinds) kind))

  (method put! (self (param kind SYMBOL "A kind of line") (param lines LIST "Its lines, newest first"))
    (doc "The lines of KIND made LINES, the newest KEEP of them; the file is not written."
      (returns History "self")
      (example "(let ((h (History make () 10))) (h put! 'cmd (list \"a\")) (h of 'cmd))" "(\"a\")"))
    (set-field! 'kinds (%hs-put (field 'kinds) (field 'keep) kind lines))
    self)

  (method add! (self (param kind SYMBOL "A kind of line") (param text STRING "The line entered"))
    (doc "TEXT the newest line of KIND, an older copy dropped, and appended to the file. A blank line is not kept."
      (returns History "self")
      (example "(let ((h (History make () 10))) (h add! 'cmd \"b\") (h add! 'cmd \"a\") (h add! 'cmd \"b\") (h of 'cmd))" "(\"b\" \"a\")"))
    (unless (str=? (Str8 trim text) "")
      (do (set-field! 'kinds (%hs-line (field 'keep) (field 'kinds) (Str8 append (symbol->str kind) " " text)))
          (%hs-append (field 'path) kind text)))
    self))

(provide editor/history History history-file)

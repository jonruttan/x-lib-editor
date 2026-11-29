# editor/history
# @weight 1

A History holds a list for each kind of line, newest first, kept in a file
a line a time.

## in memory

### each kind its own, newest first, a copy moved to the front

```x
(let ((h (History make () 10)))
  (h add! 'cmd "a") (h add! 'cmd "b") (h add! 'cell "c") (h add! 'cmd "a") (h add! 'cmd "  ")
  (list (h of 'cmd) (h of 'cell) (h of 'none)))
```
---
    (("a" "b") ("c") ())

### KEEP lines of a kind

```x
(let ((h (History make () 2)))
  (h add! 'cmd "a") (h add! 'cmd "b") (h add! 'cmd "c")
  (h of 'cmd))
```
---
    ("c" "b")

## the file

### lines added are kept in the file and read back

```x
(let ((path (Str8 append (rest (File temp "/tmp/x-editor-history-")) ".d/x/app-history")))
  (let ((h (History make path 10)))
    (h add! 'cmd "ls a") (h add! 'cell "C-4") (h add! 'cmd "ls b") (h add! 'cmd "ls a")
    (def lines (File read-lines path))
    (let ((back (History make path 10)))
      (list lines (back of 'cmd) (back of 'cell)))))
```
---
    (("cmd ls a" "cell C-4" "cmd ls b" "cmd ls a") ("ls a" "ls b") ("C-4"))

### no file is an empty history

```x
(null? ((History make "/nonexistent/x-editor-history" 10) of (lit cmd)))
```
---
    #t

### the application's file

```x
(not (null? (Str8 index-of "/x/tracker-history" (History file "tracker"))))
```
---
    #t

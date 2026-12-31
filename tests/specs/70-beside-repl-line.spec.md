# editor/line beside x/repl/line
# @weight 1

x-lang's x/repl/line has a class `Line` in the root. editor/line's `Line`
is the module's own, so both load, and a file takes editor's with
`(import editor/line Line)`.

## both loaded

### x/repl/line loads after editor/line, and an import still answers editor's Line

The line made holds "ab". Once x/repl/line has loaded, the root's `Line` is
its class, which is not the class the import answers.

```x
(import x/repl/line)
(list ((fn (_) (import editor/line Line) ((Line make 'cmd "ab" ()) text)))
      (eq? Line ((fn (_) (import editor/line Line) Line))))
```
---
    ("ab" #f)

; 'raise E;' inside 'on E: ... do' re-raises by instance, which RESETS the
; exception's stack trace. Use a bare 'raise;' to preserve the original origin.
; Precise: the raised identifier must equal the handler's exception variable
; (single-statement handler form, or a statement of the handler's begin..end block).
((exceptionHandler
  variable: (identifier) @var
  body: (raise
    exception: (identifier) @reraised) @warn)
  (#eq? @var @reraised))
((exceptionHandler
  variable: (identifier) @var
  body: (block (raise
    exception: (identifier) @reraised) @warn))
  (#eq? @var @reraised))
; The same below an if of the handler: the arm itself, a block in the arm, and an if in the else arm.
((exceptionHandler
  variable: (identifier) @var
  body: [
    (if (raise exception: (identifier) @reraised) @warn)
    (ifElse (raise exception: (identifier) @reraised) @warn)
    (if (block (raise exception: (identifier) @reraised) @warn))
    (ifElse (block (raise exception: (identifier) @reraised) @warn))
  ])
  (#eq? @var @reraised))
((exceptionHandler
  variable: (identifier) @var
  body: (block [
    (if (raise exception: (identifier) @reraised) @warn)
    (ifElse (raise exception: (identifier) @reraised) @warn)
    (if (block (raise exception: (identifier) @reraised) @warn))
    (ifElse (block (raise exception: (identifier) @reraised) @warn))
    (ifElse (if (raise exception: (identifier) @reraised) @warn))
    (ifElse (ifElse (raise exception: (identifier) @reraised) @warn))
    (ifElse (if (block (raise exception: (identifier) @reraised) @warn)))
    (ifElse (ifElse (block (raise exception: (identifier) @reraised) @warn)))
  ]))
  (#eq? @var @reraised))

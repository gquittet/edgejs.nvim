[
  (block)
  (component end: (end_directive))
  (slot end: (end_directive))
] @block.outer

(block
  [
    body: (_)
    (branch)
  ]+ @block.inner)

(component body: (_)+ @block.inner)
(slot body: (_)+ @block.inner)

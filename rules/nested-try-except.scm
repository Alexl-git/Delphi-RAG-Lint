; Sonar S1141: a try..except nested in another try..except. Reported on the
; INNER try. Only the direct nesting is seen (the inner try is the statement
; list of the outer try body or handler, or a direct child of one); a try..finally
; on either side is left alone -- resource cleanup around a handler is the normal shape.
([
  (try (_ (try (kExcept)) @warn) (kExcept))
  (try (kExcept) (_ (try (kExcept)) @warn))
])

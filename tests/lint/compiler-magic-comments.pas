unit MagicComments;

interface

implementation

uses SysUtils;

procedure Bad;
begin
  // TODO: finish this
  raise ENotImplemented.Create('later');    // HIT: todo-left merge, an unfinished-work marker
end;

procedure Good;
begin
  // DEBUG_MODE only, not a work item
  raise EArgumentException.Create('bad');   // NOT: an ordinary exception
end;

{ v160 FP-NOISE: a work-item marker word OPENS a comment (or a line of a block
  comment), or is written as a work item anywhere (marker word plus a colon, or
  plus an -o owner flag). The same word used in PROSE about markers is not a
  work item -- on YADF, whose job is writing such markers, 12 of 13 were prose. }
procedure Markers;
begin
  { TODO -oAlex -cGeneral : the classic IDE To-Do form }
  // FIXME handle the empty list
  (* HACK: the IDE caches this *)
  // XXX
  // done for now. TODO: drop after 2027
  // BUG: off by one on the last row
end;

procedure Prose;
begin
  // leave the declaration in place with a TODO.
  // The `//` TODO runs to the end of the line, so code after it is lost
  // names of the statement stay with it. A name a TODO names is poisoned
end;

/// <summary>Start of every `//` TODO the compat path inserts:
/// `// TODO -oYADF -cd10 : ...` (quoted, not a work item).</summary>
procedure Documented;
begin
end;

{
  A licence-style header block that mentions --d10 TODO flags in a sentence
  stays silent.
}

{
  Block comment whose second line opens with a marker:
  TODO remove the second pass
}

end.

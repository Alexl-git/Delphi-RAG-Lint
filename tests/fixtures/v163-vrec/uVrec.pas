unit uVrec;

{ 1.63 FOLD-VREC (F8): symbol_extras.variant_path. Pinned by tests\autotest\run_v163_VREC_variant_path.ps1.
  A path step is a variant branch ordinal (source order over the record scope, as variant_part) or the
  name of the field whose anonymous record type holds the field. }

interface

type
  TKind = (kA, kB, kC);

  { a nested variant part inside branch kB (ordinals 3 and 4), then the outer branch kC (5) AFTER it }
  TShape = record
    Id: Integer;
    case Kind: TKind of
      kA: (Width, Height: Double);
      kB: (Radius: Double;
           case Sub: Byte of
             0: (Inner: Integer);
             1: (Outer: Word));
      kC: (Side: Double);
  end;

  { negative twin: the same field names, no variant part }
  TPlain = record
    Width: Double;
    Radius: Double;
  end;

  { a tagless part whose branches hold anonymous records: one with its own variant part, one without }
  TBox = record
    case Integer of
      0: (Raw: Int64);
      1: (Pair: record
                  case Boolean of
                    False: (Lo: Integer);
                    True: (Hi: Integer);
                end);
      2: (Pt: record
                X, Y: Integer;
              end);
  end;

  { an anonymous record with a variant part in the FIXED part, then the record's own variant part:
    PLo (variant_part 1) and B (variant_part 2) do NOT share storage }
  TMix = record
    P: record
         case Boolean of
           False: (PLo: Integer);
           True: (PHi: Integer);
       end;
    case Byte of
      0: (A: Integer);
      1: (B: Integer);
  end;

procedure Show(const AShape: TShape);

implementation

procedure Show(const AShape: TShape);
begin
end;

end.
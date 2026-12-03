unit uC14Sealed;

{ 1.65 EXT165-GAPS fixture: the variant-part field fact (symbol_extras.variant_part / variant_tag /
  variant_path, read by rule C14 variant-record-punning in 1.66) on the record shapes the reader
  meets, and symbols.directives = 'sealed' on class declarations. Pinned by
  tests\autotest\run_v165_GAPS_c14_sealed.ps1. }

interface

type
  TMulti = record
    case Integer of
      0: (A, B: Integer);
      1, 2: (C: Int64);
  end;

  TAdv = record
  private
    FId: Integer;
  public
    procedure Clear;
    case Kind: Byte of
      0: (I: Integer);
      1: (S: Single);
  end;

  TOuter = class
  public type
    TInner = record
      case Boolean of
        True: (P: Pointer);
        False: (N: NativeInt);
    end;
    TNestedLeaf = class sealed
    end;
  end;

  TGen<T> = record
    case Integer of
      0: (V: T);
      1: (Raw: array[0..3] of Byte);
  end;

  TPacked = packed record
    Head: Word;
    case Integer of
      0: (Lo, Hi: Word);
      1: (Whole: Cardinal);
  end;

  TBase = class
  end;

  TLeaf = class sealed(TBase)
  end;

  TLeafNoParent = class sealed
  end;

  TAbs = class abstract(TBase)
  end;

  TPlainKid = class(TBase)
  end;

  TGenLeaf<T> = class sealed(TBase)
  end;

var
  GVar: record
    case Integer of
      0: (GI: Integer);
      1: (GS: Single);
  end;

implementation

procedure TAdv.Clear;
begin
  FId := 0;
end;

end.
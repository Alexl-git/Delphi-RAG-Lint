unit ConsecutiveSectionNested;

{ 1.70 SMALLROWS: a visibility keyword right after a NESTED type or const section is not a second
  section to merge -- it ends the nested section. Deleting it would make the fields below part of the
  nested type/const section (does not compile). Real cases: DRagLint.LSP.Server, DRagLint.Charts.PsSort.
  Positive control: consecutive-declaration-section-nested-ctl.pas. }

interface

type
  TWithType = class
  strict private type
    TEntry = record
      Id: Int64;
    end;
  strict private
    FEntries: TArray<TEntry>;
  end;

  TWithConst = class
  private const
    PAIR = 2;
  private
    FCount: Integer;
  end;

implementation

end.
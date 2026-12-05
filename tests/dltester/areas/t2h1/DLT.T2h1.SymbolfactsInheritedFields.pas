unit DLT.T2h1.SymbolfactsInheritedFields;

/// <summary>symbol_facts.reads_fields / writes_fields include fields declared on an ANCESTOR class (own fields first, then inherited nearest-first, a shadowed field once, a generic base resolved, an unknown identifier never fabricated), resolved by the facts-inherited post-pass under `index --rebuild`, and a no-op incremental run keeps every facts row byte-identical.</summary>
/// <remarks>Twin of tests\autotest\run_symbolfacts_inherited_fields.ps1 (15 tests, same expectations). The base unit sorts after the child so a parse-order-dependent implementation cannot pass by luck; 7 routines carry facts. The runs happen once, in the fixture set-up; category t2h1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_symbolfacts_inherited_fields.ps1 twin.</summary>
  [TestFixture]
  [Category('t2h1')]
  TDLT2h1SymbolfactsInheritedFieldsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure H1SymbolfactsInheritedFieldsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T2h1.Common;

type
  TFacts = record
    Found: Boolean;
    Reads: string;
    Writes: string;
  end;

function FactsOf(pFx: TC4Fx; const pDb, pQn: string): TFacts;
begin
  Result:= Default(TFacts);
  var Rows: TArray<TArray<string>>:= TT2h.Rows(pFx, pDb, 'SELECT f.reads_fields, f.writes_fields FROM symbol_facts f JOIN symbols s ON s.id=f.symbol_id WHERE s.qualified_name=''' + pQn + '''');  // dl:ok sql-injection-concat@d782 -- REVIEWED 2026-12-03 DTEST2h: fixture query over fixed identifiers, run read-only against a scratch index
  if Length(Rows) = 1 then
  begin
    Result.Found:= True;
    Result.Reads:= Rows[0][0];
    Result.Writes:= Rows[0][1];
  end;
end;

function AllFacts(pFx: TC4Fx; const pDb: string; out pCount: Integer): string;
begin
  Result:= '';
  var Rows: TArray<TArray<string>>:= TT2h.Rows(pFx, pDb, 'SELECT s.qualified_name AS q, f.reads_fields AS r, f.writes_fields AS w FROM symbol_facts f JOIN symbols s ON s.id=f.symbol_id ORDER BY s.qualified_name');
  pCount:= Length(Rows);
  for var Row: TArray<string> in Rows do
    Result:= Result + Row[0] + '|' + Row[1] + '|' + Row[2] + #10;
end;

procedure TDLT2h1SymbolfactsInheritedFieldsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2hinhf');
  try
    Fx.Put('ifXBase.pas', 'unit ifXBase;'#10#10'interface'#10#10'type'#10'  TPlainBase = class'#10'  protected'#10'    FBaseField: Integer;'#10 +
      '    FName: string;'#10'  end;'#10#10'  TGenBase<T> = class'#10'  protected'#10'    FModified: Boolean;'#10'    FItem: T;'#10'  end;'#10#10 +
      '  TGrand = class'#10'  protected'#10'    FG: Integer;'#10'  end;'#10#10'  TMid = class(TGrand)'#10'  protected'#10'    FM: Integer;'#10 +
      '  end;'#10#10'implementation'#10#10'end.'#10);
    Fx.Put('ifChild.pas', 'unit ifChild;'#10#10'interface'#10#10'uses ifXBase;'#10#10'type'#10'  TChild = class(TPlainBase)'#10'  private'#10 +
      '    FName: string;'#10'    FOwn: Integer;'#10'  public'#10'    procedure WriteInherited;'#10'    procedure WriteShadowed;'#10 +
      '    procedure WriteUnknown;'#10'    procedure WriteOwnOnly;'#10'    procedure ReadInherited;'#10'  end;'#10#10 +
      '  TGenChild = class(TGenBase<Integer>)'#10'  public'#10'    procedure Touch;'#10'  end;'#10#10'  TLeaf = class(TMid)'#10'  public'#10 +
      '    procedure WriteBoth;'#10'  end;'#10#10'implementation'#10#10'procedure TLeaf.WriteBoth;'#10'begin'#10'  FG := 1;'#10'  FM := 2;'#10'end;'#10#10 +
      'procedure TChild.WriteInherited;'#10'begin'#10'  FOwn := 1;'#10'  FBaseField := 2;'#10'end;'#10#10'procedure TChild.WriteShadowed;'#10 +
      'begin'#10'  FName := ''x'';'#10'end;'#10#10'procedure TChild.WriteUnknown;'#10'begin'#10'  NotAFieldAnywhere := 3;'#10'end;'#10#10 +
      'procedure TChild.WriteOwnOnly;'#10'begin'#10'  FOwn := 4;'#10'end;'#10#10'procedure TChild.ReadInherited;'#10'var'#10'  X: Integer;'#10 +
      'begin'#10'  X := FBaseField + FOwn;'#10'end;'#10#10'procedure TGenChild.Touch;'#10'begin'#10'  FItem := 1;'#10'  FModified := True;'#10'end;'#10#10'end.'#10);
    var Db: string:= Fx.P('if.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.Work, '--db', Db, '--rebuild']);
    FRec.Add('rebuild', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    FRec.Add('F2stage', C4Rx(R.Out, 'stage: ancestry') and C4Rx(R.Out, 'stage: facts-inherited'), 'stages missing in: ' + R.Out);
    var F: TFacts:= FactsOf(Fx, Db, 'ifChild.TChild.WriteInherited');
    FRec.Add('F1F3', F.Found and (F.Writes = 'FOwn, FBaseField'), 'WriteInherited writes=' + F.Writes);
    F:= FactsOf(Fx, Db, 'ifChild.TChild.WriteShadowed');
    FRec.Add('F4', F.Found and (F.Writes = 'FName'), 'WriteShadowed writes=' + F.Writes);
    F:= FactsOf(Fx, Db, 'ifChild.TChild.WriteUnknown');
    FRec.Add('F5', F.Found and (F.Writes = ''), 'WriteUnknown fabricated writes=' + F.Writes);
    F:= FactsOf(Fx, Db, 'ifChild.TChild.WriteOwnOnly');
    FRec.Add('F1own', F.Found and (F.Writes = 'FOwn'), 'WriteOwnOnly writes=' + F.Writes);
    F:= FactsOf(Fx, Db, 'ifChild.TChild.ReadInherited');
    FRec.Add('F1reads', F.Found and C4Rx(F.Reads, '\bFBaseField\b') and C4Rx(F.Reads, '\bFOwn\b'), 'ReadInherited reads=' + F.Reads);
    FRec.Add('F1local', F.Found and not C4Rx(F.Reads, '\bX\b'), 'ReadInherited lists the local X: ' + F.Reads);
    F:= FactsOf(Fx, Db, 'ifChild.TGenChild.Touch');
    FRec.Add('F2generic', F.Found and (F.Writes = 'FItem, FModified'), 'Touch writes=' + F.Writes);
    F:= FactsOf(Fx, Db, 'ifChild.TLeaf.WriteBoth');
    FRec.Add('F3chain', F.Found and (F.Writes = 'FM, FG'), 'WriteBoth writes=' + F.Writes);
    var CntBefore: Integer;
    var Before: string:= AllFacts(Fx, Db, CntBefore);
    var R2: TC4Res:= Fx.Run(['index', Fx.Work, '--db', Db]);
    FRec.Add('F7exit', R2.Code = 0, 'exit=' + IntToStr(R2.Code));
    FRec.Add('F7stage', C4Rx(R2.Out, 'stage: facts-inherited'), 'no-op run printed no facts-inherited stage: ' + R2.Out);
    var CntAfter: Integer;
    var After: string:= AllFacts(Fx, Db, CntAfter);
    FRec.Add('F7same', (CntBefore = 7) and (Before = After), 'facts rows before=' + IntToStr(CntBefore) + ' after=' + IntToStr(CntAfter) + ' / ' + Before + ' vs ' + After);  // dl:ok magic-literal@1f34 -- REVIEWED 2026-12-03 DTEST2h: expected value of the twinned runner check (a version, line number or count the runner asserts)
    F:= FactsOf(Fx, Db, 'ifChild.TChild.WriteInherited');
    FRec.Add('F7facts', F.Writes = 'FOwn, FBaseField', 'after the no-op run WriteInherited writes=' + F.Writes);
    var N: TArray<string>:= TT2h.Col0(Fx, Db, 'SELECT COUNT(*) AS n FROM symbol_facts');
    FRec.Add('control', (Length(N) = 1) and (N[0] = '7'), 'symbol_facts rows: ' + (if Length(N) = 1 then N[0] else '<none>'));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2h1SymbolfactsInheritedFieldsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2h1SymbolfactsInheritedFieldsTest.H1SymbolfactsInheritedFieldsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('H1SymbolfactsInheritedFieldsCheck', ['rebuild', 'F2stage', 'F1F3', 'F4', 'F5', 'F1own', 'F1reads', 'F1local', 'F2generic', 'F3chain', 'F7exit', 'F7stage', 'F7same', 'F7facts', 'control']);
  TDUnitX.RegisterTestFixture(TDLT2h1SymbolfactsInheritedFieldsTest);

end.

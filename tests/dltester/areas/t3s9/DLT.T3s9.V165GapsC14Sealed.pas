unit DLT.T3s9.V165GapsC14Sealed;

/// <summary>Twin of run_v165_GAPS_c14_sealed.ps1 (1.65 EXT165-GAPS): pins the two extractor facts the 1.66 readers need, on tests\fixtures\v165-c14-sealed (uC14Sealed.pas): C14 variant-record punning (symbol_extras.variant_part / variant_tag / variant_path: V1 multi-name fields and a multi-label branch, V2 an advanced record with a fixed field before the part and a tag, V3 a nested record, a generic record, a packed record with a fixed head and the anonymous record of a global var) and the sealed class directive (S1 sealed on TLeaf, TLeafNoParent, TOuter.TNestedLeaf, TGenLeaf; S2 negative twin TBase, TAbs, TPlainKid, TOuter).</summary>
/// <remarks>27 runner checks -> 27 tests, 1:1 (ids = the runner's Check names): index exit 0, rows read, V1 x3, V2 x4, V3 x10, S1 x4, S2 x4. The runner's -Fixture switch (a hand-flattened copy that must make the checks FAIL) is a positive-control mode, not a Check line, and is not twinned. The runner's scratch folder is $env:TEMP\dl-v165-c14s-ID; the twin works in a scratch folder under the run root. The engine is a SPAWNED engine (DLT.T3s1.Common TT3.Go; `sql --json --limit 0`). Category t3s9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v165_GAPS_c14_sealed.ps1 twin.</summary>
  [TestFixture]
  [Category('t3s9')]
  TDLT3s9V165GapsC14SealedTest = class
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
    procedure T1C14SealedCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T3s1.Common,
  DLT.T3s9.Common;

type
  /// <summary>One Field(...) line of the runner: label, symbol (or leaf field name), expected part / tag / path; part -1 = no symbol_extras row.</summary>
  TFieldSpec = record
    Id: string;
    Name: string;
    IsLeaf: Boolean;
    Part: Integer;
    Tag: Integer;
    Path: string;
  end;

const
  ID_INDEX = 'index exit 0';
  ID_ROWS = 'rows read';
  UNIT_PREFIX = 'uC14Sealed.';
  NO_ROW = -1;
  QUERY = 'SELECT s.qualified_name AS qn, s.kind AS kind, s.directives AS dir, x.symbol_id AS xid, x.variant_part AS vpart, x.variant_tag AS vtag, ' +
    'x.variant_path AS vpath FROM symbols s LEFT JOIN symbol_extras x ON x.symbol_id = s.id WHERE s.kind IN (''field'', ''class'')';
  FIELDS: array[0..16] of TFieldSpec = (
    (Id: 'V1 TMulti.A part 1 path 1'; Name: 'TMulti.A'; IsLeaf: False; Part: 1; Tag: 0; Path: '1'),
    (Id: 'V1 TMulti.B part 1 path 1'; Name: 'TMulti.B'; IsLeaf: False; Part: 1; Tag: 0; Path: '1'),
    (Id: 'V1 TMulti.C part 2 path 2'; Name: 'TMulti.C'; IsLeaf: False; Part: 2; Tag: 0; Path: '2'),
    (Id: 'V2 TAdv.FId no row'; Name: 'TAdv.FId'; IsLeaf: False; Part: NO_ROW; Tag: 0; Path: ''),
    (Id: 'V2 TAdv.Kind tag, path ""'; Name: 'TAdv.Kind'; IsLeaf: False; Part: 0; Tag: 1; Path: ''),
    (Id: 'V2 TAdv.I part 1'; Name: 'TAdv.I'; IsLeaf: False; Part: 1; Tag: 0; Path: '1'),
    (Id: 'V2 TAdv.S part 2'; Name: 'TAdv.S'; IsLeaf: False; Part: 2; Tag: 0; Path: '2'),
    (Id: 'V3 TOuter.TInner.P part 1'; Name: 'TOuter.TInner.P'; IsLeaf: False; Part: 1; Tag: 0; Path: '1'),
    (Id: 'V3 TOuter.TInner.N part 2'; Name: 'TOuter.TInner.N'; IsLeaf: False; Part: 2; Tag: 0; Path: '2'),
    (Id: 'V3 TGen.V part 1'; Name: 'TGen.V'; IsLeaf: False; Part: 1; Tag: 0; Path: '1'),
    (Id: 'V3 TGen.Raw part 2'; Name: 'TGen.Raw'; IsLeaf: False; Part: 2; Tag: 0; Path: '2'),
    (Id: 'V3 TPacked.Head no row'; Name: 'TPacked.Head'; IsLeaf: False; Part: NO_ROW; Tag: 0; Path: ''),
    (Id: 'V3 TPacked.Lo part 1'; Name: 'TPacked.Lo'; IsLeaf: False; Part: 1; Tag: 0; Path: '1'),
    (Id: 'V3 TPacked.Hi part 1'; Name: 'TPacked.Hi'; IsLeaf: False; Part: 1; Tag: 0; Path: '1'),
    (Id: 'V3 TPacked.Whole part 2'; Name: 'TPacked.Whole'; IsLeaf: False; Part: 2; Tag: 0; Path: '2'),
    (Id: 'V3 GVar GI part 1'; Name: 'GI'; IsLeaf: True; Part: 1; Tag: 0; Path: '1'),
    (Id: 'V3 GVar GS part 2'; Name: 'GS'; IsLeaf: True; Part: 2; Tag: 0; Path: '2'));
  SEALED_CLASSES: array[0..3] of string = ('TLeaf', 'TLeafNoParent', 'TOuter.TNestedLeaf', 'TGenLeaf');
  PLAIN_CLASSES: array[0..3] of string = ('TBase', 'TAbs', 'TPlainKid', 'TOuter');

function IdSealed(const pName: string): string;
begin
  Result:= 'S1 ' + pName + ' sealed';
end;

function IdPlain(const pName: string): string;
begin
  Result:= 'S2 ' + pName + ' not sealed';
end;

/// <summary>The runners' One / Leaf: the single row of a symbol, or nil.</summary>
function FindRow(const pRows: TArray<TArray<string>>; const pName: string; pIsLeaf: Boolean): TArray<string>;
begin
  Result:= nil;
  var Hits: Integer:= 0;
  for var R: TArray<string> in pRows do
    if (if pIsLeaf then SameText(R[1], 'field') and R[0].EndsWith('.' + pName, True) else SameText(R[0], UNIT_PREFIX + pName)) then
    begin
      Inc(Hits);
      Result:= R;
    end;
  if Hits <> 1 then
    Result:= nil;
end;

procedure TDLT3s9V165GapsC14SealedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t3s9c14s');
  try
    Fx.CopyFixture('tests\fixtures\v165-c14-sealed', 'fx');
    var Db: string:= Fx.P('c14s.sqlite');
    FRec.Add(ID_INDEX, TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]).ExitCode = 0);
    var Rows: TArray<TArray<string>>:= TT9.SqlAll(Fx, Db, QUERY).Rows;
    FRec.Add(ID_ROWS, Length(Rows) > 0, 'n=' + IntToStr(Length(Rows)));
    for var F: TFieldSpec in FIELDS do
    begin
      var R: TArray<string>:= FindRow(Rows, F.Name, F.IsLeaf);
      if R = nil then
        FRec.Add(F.Id, False, 'no symbol')
      else if F.Part = NO_ROW then
        FRec.Add(F.Id, R[3] = '', 'xid=' + R[3])
      else
        FRec.Add(F.Id, (R[4] = IntToStr(F.Part)) and (R[5] = IntToStr(F.Tag)) and (R[6] = F.Path),
          Format('got part=%s tag=%s path=''%s''', [R[4], R[5], R[6]]));
    end;
    for var Q: string in SEALED_CLASSES do
    begin
      var R: TArray<string>:= FindRow(Rows, Q, False);
      FRec.Add(IdSealed(Q), (R <> nil) and C4Rx(R[2], '(^|\s|,)sealed($|\s|,)'), 'dir=''' + (if R = nil then '' else R[2]) + '''');
    end;
    for var Q: string in PLAIN_CLASSES do
    begin
      var R: TArray<string>:= FindRow(Rows, Q, False);
      FRec.Add(IdPlain(Q), (R <> nil) and not C4Rx(R[2], 'sealed'), 'dir=''' + (if R = nil then '' else R[2]) + '''');
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT3s9V165GapsC14SealedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT3s9V165GapsC14SealedTest.T1C14SealedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

/// <summary>The test ids in the runner's order.</summary>
function Ids: TArray<string>;
begin
  Result:= [ID_INDEX, ID_ROWS];
  for var F: TFieldSpec in FIELDS do
    Result:= Result + [F.Id];
  for var Q: string in SEALED_CLASSES do
    Result:= Result + [IdSealed(Q)];
  for var Q: string in PLAIN_CLASSES do
    Result:= Result + [IdPlain(Q)];
end;

initialization
  TC4Registry.Add('T1C14SealedCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT3s9V165GapsC14SealedTest);

end.

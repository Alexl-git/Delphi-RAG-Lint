unit DLT.T4cs5.RenameNestedLocal;

/// <summary>Twin of run_rename_nested_local.ps1 (wave 148 RN item 1): renaming a routine's local R (via `--kind param` at the declaration and via `--kind symbol NlA.Outer.R`) must not edit a NESTED routine's own same-named var or const, and must keep every outer use (including the nested UsesOuter, which has no own R) and the header-arg shadowing; `--apply` of the param form rewrites the outer uses and keeps the nested own R.</summary>
/// <remarks>12 runner checks (2 forms x 5, a1, a2) -> 12 tests, 1:1. Spawned engine; UNGATED switch set for the run. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_nested_local.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5RenameNestedLocalTest = class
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
    procedure T1NestedLocalCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.T4cs5.Common;  // dl:ok uses-global-census@34d1 -- REVIEWED 2026-12-07 LINT168: the twin names only the s5_ungated const of the shared Common unit by design: Common is the one fixture-constants unit of the area and the twins must stay independent of its other helpers

const
  FORMS: array[0..1] of string = ('param', 'symbol');
  ID_A1 = 'a1 outer renamed';
  ID_A2 = 'a2 nested own R kept';

function IdFor(const pForm, pTag: string): string;
begin
  if pTag = 'n0' then
    Exit(pForm + ' n0 plan parsed');
  if pTag = 'n1' then
    Exit(pForm + ' n1 no edit in a nested routine''s own var R');
  if pTag = 'n2' then
    Exit(pForm + ' n2 no edit in a nested routine''s own const R');
  if pTag = 'p1' then
    Exit(pForm + ' p1 POSITIVE CONTROL: every outer R use incl. nested UsesOuter edited (5 edits)');
  Result:= pForm + ' p2 header-arg shadowing holds (OwnArg R:= 9 untouched)';
end;

/// <summary>All check ids in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= nil;
  for var F: string in FORMS do
    Result:= Result + [IdFor(F, 'n0'), IdFor(F, 'n1'), IdFor(F, 'n2'), IdFor(F, 'p1'), IdFor(F, 'p2')];
  Result:= Result + [ID_A1, ID_A2];
end;

function UnitLines: TArray<string>;
begin
  Result:= ['unit NlA;', '', 'interface', '', 'procedure Outer;', '', 'implementation', '',
    'procedure Outer;', 'var', '  R: Integer;', '',
    '  procedure UsesOuter;', '  begin', '    R:= R + 1;', '  end;', '',
    '  procedure OwnVar;', '  var', '    R: Integer;', '  begin', '    R:= 5;', '    Inc(R);', '  end;', '',
    '  procedure OwnConst;', '  const', '    R = 7;', '  begin', '    if R > 0 then Exit;', '  end;', '',
    '  procedure OwnArg(R: Integer);', '  begin', '    R:= 9;', '  end;', '',
    'begin', '  R:= 1;', '  UsesOuter;', '  OwnVar;', '  OwnConst;', '  OwnArg(R);', 'end;', '', 'end.', ''];
end;

function Contains(const pList: TArray<Integer>; pV: Integer): Boolean;
begin
  Result:= False;
  for var X: Integer in pList do
    if X = pV then
      Exit(True);
end;

procedure TDLT4cs5RenameNestedLocalTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= S5SetEnv(S5_UNGATED, '1');
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5nested');
  try
    var Unit1: TArray<string>:= UnitLines;
    var Path: string:= Fx.P('src\NlA.pas');
    Fx.Put('src\NlA.pas', string.Join(#13#10, Unit1));
    var Db: string:= Fx.P('fx.sqlite');
    S5Go(Fx, Fx.Work, ['index', Fx.P('src'), '--db', Db, '--library-db', 'none']);
    var LineOf: TFunc<string, Integer>:= function(pExact: string): Integer
      begin
        Result:= 0;
        for var I: Integer:= 0 to High(Unit1) do
          if CompareStr(Unit1[I], pExact) = 0 then
            Exit(I + 1);
      end;
    var DeclLine: Integer:= LineOf('  R: Integer;');
    var Outer: TArray<Integer>:= [LineOf('    R:= R + 1;'), LineOf('  R:= 1;'), LineOf('  OwnArg(R);'), DeclLine];
    var OwnVar: TArray<Integer>:= [LineOf('    R: Integer;'), LineOf('    R:= 5;'), LineOf('    Inc(R);')];
    var OwnConst: TArray<Integer>:= [LineOf('    R = 7;'), LineOf('    if R > 0 then Exit;')];
    for var Form: string in FORMS do
    begin
      var R: TDLProcResult:= (if Form = 'param'
        then S5Go(Fx, Fx.Work, ['rename', '--kind', 'param', '--in', Path, '--line', IntToStr(DeclLine), '--col', '3', '--to', 'RCount', '--db', Db, '--plan', '--json'])
        else S5Go(Fx, Fx.Work, ['rename', '--kind', 'symbol', '--name', 'NlA.Outer.R', '--to', 'RCount', '--db', Db, '--library-db', 'none', '--plan', '--json']));
      var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
      try
        var Got: TArray<Integer>:= nil;
        for var E: TJSONObject in C4Objs(J, 'edits') do
          Got:= Got + [C4Int(E, 'line')];
        FRec.Add(IdFor(Form, 'n0'), J <> nil, R.StdOut);
        var BadV: string:= '';
        var BadC: string:= '';
        var Miss: string:= '';
        for var G: Integer in Got do
        begin
          if Contains(OwnVar, G) then
            BadV:= BadV + IntToStr(G) + ',';
          if Contains(OwnConst, G) then
            BadC:= BadC + IntToStr(G) + ',';
        end;
        for var O: Integer in Outer do
          if not Contains(Got, O) then
            Miss:= Miss + IntToStr(O) + ',';
        FRec.Add(IdFor(Form, 'n1'), BadV = '', 'edited lines ' + BadV);
        FRec.Add(IdFor(Form, 'n2'), BadC = '', 'edited lines ' + BadC);
        FRec.Add(IdFor(Form, 'p1'), (Miss = '') and (Length(Got) = 5), 'missing ' + Miss + ' got ' + Length(Got).ToString);  // dl:ok magic-literal@0af1 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
        FRec.Add(IdFor(Form, 'p2'), not Contains(Got, LineOf('    R:= 9;')), '');
      finally
        J.Free;
      end;
    end;
    var Ap: TDLProcResult:= S5Go(Fx, Fx.Work, ['rename', '--kind', 'param', '--in', Path, '--line', IntToStr(DeclLine), '--col', '3', '--to', 'RCount', '--db', Db, '--apply']);
    var T: string:= TFile.ReadAllText(Path, TEncoding.ASCII);
    FRec.Add(ID_A1, C4Rx(T, 'RCount:= RCount \+ 1;') and C4Rx(T, '  RCount:= 1;'), Ap.Both);
    FRec.Add(ID_A2, C4Rx(T, '    R:= 5;\s+Inc\(R\);') and C4Rx(T, '    R = 7;'), T);
  finally
    Fx.Free;
    S5RestoreEnv(S5_UNGATED, Saved);
  end;
end;

procedure TDLT4cs5RenameNestedLocalTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5RenameNestedLocalTest.T1NestedLocalCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NestedLocalCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4cs5RenameNestedLocalTest);

end.

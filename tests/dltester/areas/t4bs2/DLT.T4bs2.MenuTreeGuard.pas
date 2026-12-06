unit DLT.T4bs2.MenuTreeGuard;

/// <summary>Twin of run_menu_tree_guard.ps1 (DTEST4B slice 2, 1.68): menu-tree over the menutree fixture: --format paths equals the golden cell by cell (with a one-cell positive control), --format json schema and root counts, the no --db refusal (exit 2) and the stale index refusal (exit 3).</summary>
/// <remarks>Spawned engine on a scratch copy of tests\fixtures\menutree. Test count = the runner's Check count, one test per check id. Category t4bs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_menu_tree_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs2')]
  TDLT4bs2MenuTreeGuardTest = class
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
    procedure T1MenuTreeGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Process,
  DLT.T3s1.Common,
  System.Classes,
  System.JSON,
  System.RegularExpressions;

function GetRows(const pText: string; pHasSource: Boolean): TArray<string>;  // dl:ok boolean-flag-parameter@6d90 -- REVIEWED 2026-12-06 DTEST4B: mirrors the runner Get-Rows helper one to one; both shapes share the row split
begin
  var Rows: TArray<string>:= nil;
  var L: TStringList:= TStringList.Create;
  try
    L.Text:= pText;
    for var Line: string in L do
    begin
      if Trim(Line) = '' then
        Continue;
      var C: TArray<string>:= Line.Split([#9]);
      if Line.StartsWith('## ') then
        Rows:= Rows + [Trim(Line)]
      else if pHasSource and (Length(C) = 4) then  // dl:ok magic-literal@cbc1 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
        Rows:= Rows + [C[0] + '|' + C[1] + '|' + C[3]]
      else if (not pHasSource) and (Length(C) = 3) then  // dl:ok magic-literal@e839 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
        Rows:= Rows + [C[0] + '|' + C[1] + '|' + C[2]]
      else
        Rows:= Rows + ['<malformed: ' + Line + '>'];
    end;
  finally
    L.Free;
  end;
  Result:= Rows;
end;

function CompareRows(const pWant, pGot: TArray<string>): TArray<string>;
begin
  var Bad: TArray<string>:= nil;
  if Length(pWant) <> Length(pGot) then
    Bad:= Bad + [Format('row count want %d got %d', [Length(pWant), Length(pGot)])];
  for var I: Integer:= 0 to High(pWant) do
  begin
    var G: string:= (if I < Length(pGot) then pGot[I] else '<no row>');
    if pWant[I] <> G then
      Bad:= Bad + [Format('row %d: want [%s] got [%s]', [I + 1, pWant[I], G])];
  end;
  Result:= Bad;
end;

procedure TDLT4bs2MenuTreeGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs2menutree');
  try
    Fx.CopyFixture('tests\fixtures\menutree', 'fx');
    var Proj: string:= Fx.P('fx\MenuTreeFixture.dproj');
    var Db: string:= Fx.P('fixture.sqlite');
    TT3.Go(Fx, ['index', '--project', Proj, '--db', Db]);
    var Want: TArray<string>:= GetRows(Fx.Text('fx\expected-paths.txt'), False);
    FRec.Add('golden has rows', Length(Want) >= 10, IntToStr(Length(Want)));  // dl:ok magic-literal@b037 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    var Paths: TDLProcResult:= TT3.Go(Fx, ['menu-tree', '--project', Proj, '--db', Db, '--format', 'paths']);
    FRec.Add('menu-tree --format paths exits 0', Paths.ExitCode = 0, 'exit ' + IntToStr(Paths.ExitCode));
    var Got: TArray<string>:= GetRows(Paths.StdOut, True);
    var Bad: TArray<string>:= CompareRows(Want, Got);
    FRec.Add('paths equal expected-paths.txt cell by cell', Length(Bad) = 0, string.Join('; ', Copy(Bad, 0, 5)));  // dl:ok magic-literal@edb8 -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    var Seeded: TArray<string>:= Copy(Want);
    Seeded[1]:= TRegEx.Replace(Seeded[1], '\|certain$', '|derived', [roIgnoreCase]);
    var Ctl: TArray<string>:= CompareRows(Seeded, Got);
    FRec.Add('positive control: a one-cell golden edit is reported', Length(Ctl) = 1, IntToStr(Length(Ctl)) + ' mismatch(es)');
    var Js: TDLProcResult:= TT3.Go(Fx, ['menu-tree', '--project', Proj, '--db', Db, '--format', 'json']);
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Js.StdOut);
    try
      FRec.Add('menu-tree --format json exits 0 and parses', (Js.ExitCode = 0) and (J <> nil), 'exit ' + IntToStr(Js.ExitCode));
      FRec.Add('json schema = menu-tree/1', (J <> nil) and (J.GetValue<string>('schema', '') = 'menu-tree/1'));
      var Roots: TJSONArray:= (if J <> nil then J.FindValue('roots') as TJSONArray else nil);
      var Ext: TJSONArray:= (if J <> nil then J.FindValue('external') as TJSONArray else nil);
      FRec.Add('json: two roots, five external roots', (Roots <> nil) and (Roots.Count = 2) and (Ext <> nil) and (Ext.Count = 5));  // dl:ok magic-literal@ce6e -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
    finally
      J.Free;
    end;
    var NoDb: TDLProcResult:= TT3.Go(Fx, ['menu-tree', '--project', Proj]);
    FRec.Add('no --db -> exit 2', NoDb.ExitCode = 2, 'exit ' + IntToStr(NoDb.ExitCode));
    FRec.Add('no --db -> "menu-tree: need --db"', C4Rx(NoDb.Both, 'menu-tree: need --db'));
    Fx.Put('fx\MT.Builder.pas', Fx.Text('fx\MT.Builder.pas') + #13#10'{ touched by run_menu_tree_guard }'#13#10);
    var Stale: TDLProcResult:= TT3.Go(Fx, ['menu-tree', '--project', Proj, '--db', Db, '--format', 'paths']);
    FRec.Add('touched unit -> exit 3 (stale index refused)', Stale.ExitCode = 3, 'exit ' + IntToStr(Stale.ExitCode));  // dl:ok magic-literal@e83d -- REVIEWED 2026-12-06 DTEST4B: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs2MenuTreeGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs2MenuTreeGuardTest.T1MenuTreeGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1MenuTreeGuardCheck', [
    'golden has rows', 'menu-tree --format paths exits 0', 'paths equal expected-paths.txt cell by cell', 'positive control: a one-cell golden edit is reported',
    'menu-tree --format json exits 0 and parses', 'json schema = menu-tree/1', 'json: two roots, five external roots', 'no --db -> exit 2',
    'no --db -> "menu-tree: need --db"', 'touched unit -> exit 3 (stale index refused)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4bs2MenuTreeGuardTest);

end.

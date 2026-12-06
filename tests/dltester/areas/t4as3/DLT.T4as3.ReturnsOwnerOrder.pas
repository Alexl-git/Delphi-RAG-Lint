unit DLT.T4as3.ReturnsOwnerOrder;

/// <summary>Twin of run_returns_owner_order.ps1: symbol_facts.returns_owner (and so `Owns returned:` / doc-drift) does not depend on the order in which `index` met the units; fresh index and incremental reindex store the same word, the written doc block shows `Owns returned:` for class results only, and doc-drift stays 0.</summary>
/// <remarks>Same 17 checks as the runner (its two CheckShown rounds are told apart by the state suffix of the id); fixture tests\autotest\fixtures\returns_owner_class_order copied into the scratch folder; the engine is SPAWNED. Category t4as3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_returns_owner_order.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as3')]
  TDLT4as3ReturnsOwnerOrderTest = class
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
    procedure T1ReturnsOwnerCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.RegularExpressions,
  DLT.TwinKit,
  DLT.T4as1.Common;

const
  SHOWN_STATES: array[0..1] of string = ('fresh index', 'incremental reindex');
  FACTS_SQL = 'select s.name n, coalesce(f.returns_owner,'''') ro from symbols s join symbol_facts f on f.symbol_id=s.id where s.qualified_name like ''A_User.TUser.Get%'' order by s.name';

function StoredFacts(pFx: TC4Fx; const pDb: string; out pRows: Integer): string;
begin
  var Rows: TTwinRows:= TT4.Sql(pFx, pDb, FACTS_SQL);
  pRows:= Rows.Count;
  Result:= '';
  for var I: Integer:= 0 to Rows.Count - 1 do
    Result:= Result + (if Result = '' then '' else ';') + Rows.Cell(I, 'n') + '=' + Rows.Cell(I, 'ro');
end;

function OwnsShown(const pUserFile, pMethod: string): Boolean;
begin
  var Ls: TStringList:= TStringList.Create;
  try
    Ls.LoadFromFile(pUserFile, TEncoding.ASCII);
    var At: Integer:= -1;
    for var I: Integer:= 0 to Ls.Count - 1 do
      if TRegEx.IsMatch(Ls[I], '^\s*function\s+' + pMethod + '\s*:', [roIgnoreCase]) then
      begin
        At:= I;
        Break;
      end;
    if At < 0 then
      raise EArgumentException.Create('declaration of ' + pMethod + ' not found');
    Result:= False;
    var J: Integer:= At - 1;
    while (J >= 0) and TRegEx.IsMatch(Ls[J], '^\s*///') do
    begin
      if Ls[J].Contains('Owns returned:') then
        Exit(True);
      Dec(J);
    end;
  finally
    Ls.Free;
  end;
end;

procedure CheckShown(pRec: TC4Rec; const pUser, pState: string);
begin
  pRec.Add('O7: GetWidget (non-T/I class, later unit) shows Owns returned (' + pState + ')', OwnsShown(pUser, 'GetWidget'));
  pRec.Add('O7 CONTROL: GetHandle (HWND alias, later unit) shows none (' + pState + ')', not OwnsShown(pUser, 'GetHandle'));
  pRec.Add('O7 CONTROL: GetFlags (DWORD alias, later unit) shows none (' + pState + ')', not OwnsShown(pUser, 'GetFlags'));
  pRec.Add('O7 CONTROL: GetThing and GetLocal still show Owns returned (' + pState + ')', OwnsShown(pUser, 'GetThing') and OwnsShown(pUser, 'GetLocal'));
end;

procedure TDLT4as3ReturnsOwnerOrderTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as3retowner');
  try
    Fx.CopyFixture('tests\autotest\fixtures\returns_owner_class_order');
    var Db: string:= Fx.P('q.sqlite');
    var User: string:= Fx.P('A_User.pas');
    var Ix1: Integer:= TT4.Go(Fx, ['index', Fx.Work, '--db', Db]).ExitCode;
    FRec.Add('fresh index exits 0', Ix1 = 0, 'exit=' + IntToStr(Ix1));
    var N: Integer;
    var Full: string:= StoredFacts(Fx, Db, N);
    FRec.Add('all five methods have a facts row', N = 5, Full);  // dl:ok magic-literal@7d99 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    var Ap1: Integer:= TT4.Go(Fx, ['document', '--unit', User, '--db', Db, '--apply', '--no-backup']).ExitCode;
    FRec.Add('document --apply exits 0', Ap1 = 0, 'exit=' + IntToStr(Ap1));
    CheckShown(FRec, User, SHOWN_STATES[0]);
    TFile.AppendAllText(User, #13#10, TEncoding.ASCII);
    var Ix2: Integer:= TT4.Go(Fx, ['index', Fx.Work, '--db', Db]).ExitCode;
    FRec.Add('incremental reindex exits 0', Ix2 = 0, 'exit=' + IntToStr(Ix2));
    var Incr: string:= StoredFacts(Fx, Db, N);
    FRec.Add('stored returns_owner identical in both orders', SameText(Full, Incr), Full + ' vs ' + Incr);
    FRec.Add('POSITIVE CONTROL: GetThing (T class, later unit) borrowed in both', Full.Contains('GetThing=borrowed') and Incr.Contains('GetThing=borrowed'), Full + ' vs ' + Incr);
    FRec.Add('POSITIVE CONTROL: GetLocal (non-T/I class, same unit) borrowed in both', Full.Contains('GetLocal=borrowed') and Incr.Contains('GetLocal=borrowed'), Full + ' vs ' + Incr);
    var Drift: TArray<TTwinFind>:= TT4.Finds(Fx, ['lint', User, '--db', Db, '--rule', 'doc-engine-refresh', '--project-rules']);
    FRec.Add('doc-drift after incremental reindex is 0', Length(Drift) = 0, 'got ' + IntToStr(Length(Drift)));
    var Dry: string:= TT4.Go(Fx, ['document', '--unit', User, '--db', Db]).Both;
    FRec.Add('document after incremental reindex proposes no edit', not TRegEx.IsMatch(Dry, '^\s*(insert|delete)\b', [roMultiLine, roIgnoreCase]), Dry);
    TT4.Go(Fx, ['document', '--unit', User, '--db', Db, '--apply', '--no-backup']);
    CheckShown(FRec, User, SHOWN_STATES[1]);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as3ReturnsOwnerOrderTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as3ReturnsOwnerOrderTest.T1ReturnsOwnerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function ShownIds(const pState: string): TArray<string>;
begin
  Result:= ['O7: GetWidget (non-T/I class, later unit) shows Owns returned (' + pState + ')', 'O7 CONTROL: GetHandle (HWND alias, later unit) shows none (' + pState + ')',
    'O7 CONTROL: GetFlags (DWORD alias, later unit) shows none (' + pState + ')', 'O7 CONTROL: GetThing and GetLocal still show Owns returned (' + pState + ')'];
end;

function AllIds: TArray<string>;
begin
  Result:= ['fresh index exits 0', 'all five methods have a facts row', 'document --apply exits 0'];
  Result:= Result + ShownIds(SHOWN_STATES[0]);
  Result:= Result + ['incremental reindex exits 0', 'stored returns_owner identical in both orders', 'POSITIVE CONTROL: GetThing (T class, later unit) borrowed in both',
    'POSITIVE CONTROL: GetLocal (non-T/I class, same unit) borrowed in both', 'doc-drift after incremental reindex is 0', 'document after incremental reindex proposes no edit'];
  Result:= Result + ShownIds(SHOWN_STATES[1]);
end;

initialization
  TC4Registry.Add('T1ReturnsOwnerCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4as3ReturnsOwnerOrderTest);

end.
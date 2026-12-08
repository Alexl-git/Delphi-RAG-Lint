unit DLT.T4cs4.QueryTextNear;

/// <summary>Twin of run_query_text_near.ps1 (XERJ item 4): `query --text P --near &lt;QName&gt; --hops N` restricts a text hit to routines within N call-graph hops (callers and callees) of a seed; --hops defaults to 2 and is refused above 3; --hops-uses adds unit-uses edges; --near-boost keeps every row and puts the neighbourhood first with hop= printed.</summary>
/// <remarks>14 runner checks -> 14 tests, 1:1. Fixture: unit nearx (Seed &lt;- A &lt;- B &lt;- D, C unrelated, each holding the phrase xjphrase) and unit nearu (uses nearx, holds the phrase in U). The runner's positive control is the run without --near returning all 6 rows. Spawned engine. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_query_text_near.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4QueryTextNearTest = class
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
    procedure T1TextNearCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  ID_ALL6 = 'no --near: all 6 rows';
  ID_H1 = '--hops 1: Seed + A';
  ID_H2 = '--hops 2: Seed, A, B';
  ID_H3 = '--hops 3: Seed, A, B, D';
  ID_DEF = 'default hops is 2';
  ID_CALLEES = 'callees direction too: seed D --hops 1 = D + B';
  ID_H4EXIT = '--hops 4 exits 2';
  ID_H4TXT = '--hops 4 refusal text';
  ID_MISEXIT = '--near Missing exits 2';
  ID_MISNAME = '--near Missing names the symbol';
  ID_USES = '--hops-uses adds U';
  ID_BOOST6 = '--near-boost keeps all 6';
  ID_BOOSTFIRST = '--near-boost puts Seed, A first';
  ID_BOOSTHOP = '--near-boost prints hop=';

/// <summary>The runner's Tags: the routine tags (the word after 'xjphrase ') of every literal row, in output order.</summary>
function Tags(pFx: TC4Fx; const pDb: string; const pExtra: array of string): TArray<string>;
begin
  var A: TArray<string>:= ['query', '--text', 'xjphrase', '--kind', 'literal'];
  for var X: string in pExtra do
    A:= A + [X];
  A:= A + ['--db', pDb];
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.Text:= TT3.Go(pFx, A).StdOut;
    Result:= nil;
    for var L: string in Lines do
      if C4Rx(L, '\[pas/literal\]') then
      begin
        var M: TMatch:= TRegEx.Match(L, 'xjphrase (\w+)', [roIgnoreCase]);
        if M.Success then
          Result:= Result + [M.Groups[1].Value];
      end;
  finally
    Lines.Free;
  end;
end;

/// <summary>The runner's Same: the two lists hold the same items (sorted, joined).</summary>
function Same(const pA, pB: TArray<string>): Boolean;
begin
  var A: TArray<string>:= Copy(pA);
  var B: TArray<string>:= Copy(pB);
  TArray.Sort<string>(A);
  TArray.Sort<string>(B);
  Result:= string.Join(',', A) = string.Join(',', B);
end;

function Has(const pList: TArray<string>; const pItem: string): Boolean;
begin
  Result:= False;
  for var S: string in pList do
    if SameText(S, pItem) then
      Exit(True);
end;

procedure TDLT4cs4QueryTextNearTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4textnear');
  try
    Fx.Put('fx\nearx.pas', '''
      unit nearx;
      interface
      procedure Seed;
      procedure A;
      procedure B;
      procedure C;
      procedure D;
      implementation
      procedure Seed;
      begin
        WriteLn('xjphrase Seed');
      end;
      procedure A;
      begin
        Seed;
        WriteLn('xjphrase A');
      end;
      procedure B;
      begin
        A;
        WriteLn('xjphrase B');
      end;
      procedure C;
      begin
        WriteLn('xjphrase C');
      end;
      procedure D;
      begin
        B;
        WriteLn('xjphrase D');
      end;
      end.
      ''');
    Fx.Put('fx\nearu.pas', '''
      unit nearu;
      interface
      procedure U;
      implementation
      uses nearx;
      procedure U;
      begin
        WriteLn('xjphrase U');
      end;
      end.
      ''');
    var Db: string:= Fx.P('fx\fx.sqlite');
    TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]);
    var All6: TArray<string>:= ['Seed', 'A', 'B', 'C', 'D', 'U'];
    var R: TArray<string>:= Tags(Fx, Db, []);
    FRec.Add(ID_ALL6, Same(R, All6), string.Join(',', R));
    R:= Tags(Fx, Db, ['--near', 'nearx.Seed', '--hops', '1']);
    FRec.Add(ID_H1, Same(R, ['Seed', 'A']), string.Join(',', R));
    R:= Tags(Fx, Db, ['--near', 'nearx.Seed', '--hops', '2']);
    FRec.Add(ID_H2, Same(R, ['Seed', 'A', 'B']), string.Join(',', R));
    R:= Tags(Fx, Db, ['--near', 'nearx.Seed', '--hops', '3']);
    FRec.Add(ID_H3, Same(R, ['Seed', 'A', 'B', 'D']), string.Join(',', R));
    R:= Tags(Fx, Db, ['--near', 'nearx.Seed']);
    FRec.Add(ID_DEF, Same(R, ['Seed', 'A', 'B']), string.Join(',', R));
    R:= Tags(Fx, Db, ['--near', 'nearx.D', '--hops', '1']);
    FRec.Add(ID_CALLEES, Same(R, ['D', 'B']), string.Join(',', R));
    var O: TDLProcResult:= TT3.Go(Fx, ['query', '--text', 'xjphrase', '--near', 'nearx.Seed', '--hops', '4', '--db', Db]);
    FRec.Add(ID_H4EXIT, O.ExitCode = 2, 'exit=' + IntToStr(O.ExitCode));
    FRec.Add(ID_H4TXT, C4Rx(O.Both, '3 hops max; use impact --depth for wider'), O.Both);
    O:= TT3.Go(Fx, ['query', '--text', 'xjphrase', '--near', 'nearx.Missing', '--db', Db]);
    FRec.Add(ID_MISEXIT, O.ExitCode = 2, 'exit=' + IntToStr(O.ExitCode));
    FRec.Add(ID_MISNAME, C4Rx(O.Both, 'nearx\.Missing'), O.Both);
    R:= Tags(Fx, Db, ['--near', 'nearx.Seed', '--hops', '1', '--hops-uses']);
    FRec.Add(ID_USES, Has(R, 'U') and Has(R, 'Seed') and Has(R, 'A') and not Has(R, 'C'), string.Join(',', R));
    R:= Tags(Fx, Db, ['--near', 'nearx.Seed', '--hops', '1', '--near-boost']);
    FRec.Add(ID_BOOST6, Same(R, All6), string.Join(',', R));
    var First2: TArray<string>:= Copy(R, 0, 2);
    TArray.Sort<string>(First2);
    FRec.Add(ID_BOOSTFIRST, string.Join(',', First2) = 'A,Seed', string.Join(',', R));
    O:= TT3.Go(Fx, ['query', '--text', 'xjphrase', '--kind', 'literal', '--near', 'nearx.Seed', '--hops', '1', '--near-boost', '--db', Db]);
    FRec.Add(ID_BOOSTHOP, C4Rx(O.StdOut, 'hop=1'), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4QueryTextNearTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4QueryTextNearTest.T1TextNearCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TextNearCheck', [ID_ALL6, ID_H1, ID_H2, ID_H3, ID_DEF, ID_CALLEES, ID_H4EXIT, ID_H4TXT, ID_MISEXIT, ID_MISNAME, ID_USES, ID_BOOST6, ID_BOOSTFIRST, ID_BOOSTHOP]);
  TDUnitX.RegisterTestFixture(TDLT4cs4QueryTextNearTest);

end.

unit DLT.T4cs6.UsesaudParity;

/// <summary>Twin of run_v152_USESAUD_parity.ps1 (1.52 lane USESAUD): `uses-audit` (the verb) and the rule unused-unit-in-uses must agree on which PROJECT units a file imports but never needs. Generated fixture: PaA exports TPaA and is used; PaB declares only a FIELD named Format; PaC exports PaCProc; PaHost uses all three and calls an unbound Format(...). Expected on both: PaB and PaC unused, PaA kept, and the two sets are equal.</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1 (ids = the runner Check names). The runner's optional -YadfDb arm (a copy of a real project DB) is not part of the default run and has no test. The fixture is written by the twin and indexed by the spawned engine. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_USESAUD_parity.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6UsesaudParityTest = class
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
    procedure T4cs6Usesaud_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_INDEX = 'V the fixture index was built';
  ID_RULE_PAC = 'control: the rule flags PaC (exports nothing PaHost names)';
  ID_PAA = 'control: neither side flags PaA (PaHost names TPaA)';
  ID_VERB_PAC = 'verb flags PaC';
  ID_VERB_PAB = 'verb flags PaB (only a MEMBER named Format; unbound Format call must not credit it)';
  ID_AGREE = 'verb and rule agree on the fixture';

/// <summary>Sorted unique names as a comma list.</summary>
function UniqueSorted(const pNames: TStrings): string;
begin
  var S: TStringList:= TStringList.Create;
  try
    S.Sorted:= True;
    S.Duplicates:= dupIgnore;
    S.CaseSensitive:= False;
    S.AddStrings(pNames);
    Result:= S.CommaText;
  finally
    S.Free;
  end;
end;

function Contains(const pCsv, pName: string): Boolean;
begin
  Result:= TTwinKit.Has(pCsv.Split([',']), pName);
end;

procedure TDLT4cs6UsesaudParityTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6usesaud');
  try
    Fx.Put('fx\PaA.pas', TT4cs6.Src(['unit PaA;', 'interface', 'type', '  TPaA = class', '  end;', 'implementation', 'end.']));
    Fx.Put('fx\PaB.pas', TT4cs6.Src(['unit PaB;', 'interface', 'type', '  TPaB = class', '    Format: Integer;', '  end;', 'implementation', 'end.']));
    Fx.Put('fx\PaC.pas', TT4cs6.Src(['unit PaC;', 'interface', 'procedure PaCProc;', 'implementation', 'procedure PaCProc;', 'begin', 'end;', 'end.']));
    Fx.Put('fx\PaHost.pas', TT4cs6.Src(['unit PaHost;', 'interface', 'uses PaA, PaB, PaC;', 'procedure Run;', 'implementation', 'procedure Run;',
      'var A: TPaA;', 'begin', '  Format(''x'', []);', 'end;', 'end.']));
    var Db: string:= Fx.P('pa.sqlite');
    FRec.Add(ID_INDEX, (TT3.Go(Fx, ['index', Fx.P('fx'), '--db', Db]).ExitCode = 0) and FileExists(Db), 'index failed');

    var Rule: TStringList:= TStringList.Create;
    var Verb: TStringList:= TStringList.Create;
    try
      for var F: TTwinFind in TTwinKit.FindsOf(TT3.Go(Fx, ['lint-all', '--db', Db, '--rule', 'unused-unit-in-uses', '--json']).StdOut) do
        if SameText(F.FileName, 'PaHost.pas') then
        begin
          var M: TMatch:= TRegEx.Match(F.Msg, 'Unit ''([^'']+)''');
          if M.Success then
            Rule.Add(M.Groups[1].Value);
        end;
      for var Line: string in TT3.Go(Fx, ['uses-audit', Fx.P('fx\PaHost.pas'), '--db', Db]).StdOut.Split([#10]) do
      begin
        var M: TMatch:= TRegEx.Match(Line, '^\s*line \d+: (\S+)\s+-- appears UNUSED', [roIgnoreCase]);
        if M.Success then
          Verb.Add(M.Groups[1].Value);
      end;
      var R: string:= UniqueSorted(Rule);
      var V: string:= UniqueSorted(Verb);
      FRec.Add(ID_RULE_PAC, Contains(R, 'PaC'), 'rule=' + R);
      FRec.Add(ID_PAA, not Contains(R, 'PaA') and not Contains(V, 'PaA'), 'rule=' + R + ' verb=' + V);
      FRec.Add(ID_VERB_PAC, Contains(V, 'PaC'), 'verb=' + V);
      FRec.Add(ID_VERB_PAB, Contains(V, 'PaB'), 'verb=' + V);
      FRec.Add(ID_AGREE, V = R, 'verb=' + V + ' rule=' + R);
    finally
      Rule.Free;
      Verb.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6UsesaudParityTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6UsesaudParityTest.T4cs6Usesaud_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6Usesaud_Check', [
    ID_INDEX,
    ID_RULE_PAC,
    ID_PAA,
    ID_VERB_PAC,
    ID_VERB_PAB,
    ID_AGREE]);
  TDUnitX.RegisterTestFixture(TDLT4cs6UsesaudParityTest);

end.

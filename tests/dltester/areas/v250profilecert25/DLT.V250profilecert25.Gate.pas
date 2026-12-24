unit DLT.V250profilecert25.Gate;

/// <summary>PROFILECERT25: `lint-all --profile cert` used to enter every project-rule block (unused-public-symbol,
/// unused-unit-in-uses, purity, ...) and filter the findings afterwards. Now lint-all hands TProjectLintRules.Run the
/// list of project ids the run keeps, so a block no cert id needs is not entered. The test counts the blocks entered
/// (DRAGLINT_DEBUG prints one [project-rule] line per block that runs): the non-selected block must be absent under
/// cert, present in the default run (control), and the selected block present in both. Findings stay the same.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>PROFILECERT25 checks over one generated unit.</summary>
  [TestFixture]
  [Category('v250profilecert25')]
  TDLTV250ProfileCertGateTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, runs the engine under cert and default and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V250ProfileCertGateCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.Classes,
  System.RegularExpressions,
  DLT.Engine,
  DLT.TwinKit;

const
  CNotSelected = '[project-rule] unused-public-symbol';
  CSelected = '[project-rule] side-effect-in-short-circuit';
  CFinding = 'index-possibly-out-of-range';

{ the rules a lint-all JSON array names, sorted, with the number of findings each: "rule:count;..." }
function RuleCounts(const pJson: string): string;
begin
  var L: TStringList:= TStringList.Create;
  try
    L.Sorted:= True;
    L.Duplicates:= dupAccept;
    for var M: TMatch in TRegEx.Matches(pJson, '"rule":\s*"([^"]+)"') do L.Add(M.Groups[1].Value);
    var Prev: string:= '';
    var N: Integer:= 0;
    Result:= '';
    for var I:= 0 to L.Count - 1 do
      if L[I] = Prev then Inc(N)
      else
      begin
        if Prev <> '' then Result:= Result + Prev + ':' + N.ToString + ';';
        Prev:= L[I];
        N:= 1;
      end;
    if Prev <> '' then Result:= Result + Prev + ':' + N.ToString + ';';
  finally
    L.Free;
  end;
end;

function NotRun(const pStdErr: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pStdErr, 'project-rule keep-filter: (\d+) id');
  Result:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
end;

procedure TDLTV250ProfileCertGateTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v250profilecert25');
  try
    var Src: string:= 'unit Pc;'#13#10#13#10'interface'#13#10#13#10'procedure Big(n, m: Integer);'#13#10#13#10 +
      'implementation'#13#10#13#10'procedure Big(n, m: Integer);'#13#10'var'#13#10'  A: array[0..9] of Integer;'#13#10 +
      '  i, k: Integer;'#13#10'begin'#13#10'  i:= n;'#13#10'  k:= m;'#13#10'  if k > 1 then A[i]:= A[k] + 1;'#13#10 +
      'end;'#13#10#13#10'end.'#13#10;
    Fx.Put('src\Pc.pas', Src);
    FRec.Add('index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]).ExitCode = 0, 'the scratch index failed');
    SetEnvironmentVariable(PChar('DRAGLINT_DEBUG'), PChar('1'));
    SetEnvironmentVariable(PChar('DRAGLINT_PROFILE'), PChar('1'));
    try
      var Full: TDLRunResult:= TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.Db, '--no-reindex', '--library-db', 'none', '--json', '--enable', CFinding]);
      var Cert: TDLRunResult:= TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.Db, '--no-reindex', '--library-db', 'none', '--json', '--profile', 'cert']);
      FRec.Add('cert: a non-selected project rule block is not entered', not Cert.StdErr.Contains(CNotSelected), 'entered under cert: ' + CNotSelected);
      FRec.Add('control: the default run enters that block', Full.StdErr.Contains(CNotSelected), 'default run lacks ' + CNotSelected);
      FRec.Add('cert: a selected project rule block is entered', Cert.StdErr.Contains(CSelected), 'cert run lacks ' + CSelected);
      FRec.Add('cert: the keep-filter counter counts the ids not run', NotRun(Cert.StdErr) > NotRun(Full.StdErr), Format('cert %d, default %d', [NotRun(Cert.StdErr), NotRun(Full.StdErr)]));
      var Cc: string:= RuleCounts(Cert.StdOut);
      var Fc: string:= RuleCounts(Full.StdOut);
      var Same: Boolean:= Cc.Contains(CFinding + ':');
      for var Item: string in Cc.Split([';'], TStringSplitOptions.ExcludeEmpty) do
        if not Fc.Contains(Item + ';') then Same:= False;
      FRec.Add('cert: same findings as the default run for its rules', Same, 'cert ' + Cc + ' vs default ' + Fc);
    finally
      SetEnvironmentVariable(PChar('DRAGLINT_DEBUG'), nil);
      SetEnvironmentVariable(PChar('DRAGLINT_PROFILE'), nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV250ProfileCertGateTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV250ProfileCertGateTest.V250ProfileCertGateCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V250ProfileCertGateCheck', ['index exit 0', 'cert: a non-selected project rule block is not entered',
    'control: the default run enters that block', 'cert: a selected project rule block is entered',
    'cert: the keep-filter counter counts the ids not run', 'cert: same findings as the default run for its rules']);
  TDUnitX.RegisterTestFixture(TDLTV250ProfileCertGateTest);

end.

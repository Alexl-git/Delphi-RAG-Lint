unit DLT.V240profilecert24.Select;

/// <summary>PROFILECERT24: `lint-all --profile cert` used to run every rule's lane and filter afterwards. Now the v151
/// lanes ask TV151FileCtx.Wants, which refuses an id the run's report filter drops, and doc-drift is not built when
/// every doc id is dropped. Findings are unchanged: the cert report equals the default report narrowed to the rules
/// the cert report names, and the rule requests skipped are counted (DRAGLINT_PROFILE: 'v151 keep-filter').</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>PROFILECERT24 checks over one generated unit (a cert-labelled finding, no cert-labelled neighbour).</summary>
  [TestFixture]
  [Category('v240profilecert24')]
  TDLTV240ProfileCertTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, runs the engine under three profiles and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V240ProfileCertCheck(const pId: string);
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
  CRule = 'index-possibly-out-of-range';
  CSwitch = 'DRAGLINT_PROFILE';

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

function Dropped(const pStdErr: string): Integer;
begin
  var M: TMatch:= TRegEx.Match(pStdErr, 'v151 keep-filter: (\d+) rule request');
  Result:= if M.Success then StrToInt(M.Groups[1].Value) else -1;
end;

procedure TDLTV240ProfileCertTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240profilecert24');
  try
    var Src: string:= 'unit Pc;'#13#10#13#10'interface'#13#10#13#10'procedure Big(n, m: Integer);'#13#10#13#10 +
      'implementation'#13#10#13#10'procedure Big(n, m: Integer);'#13#10'var'#13#10'  A: array[0..9] of Integer;'#13#10 +
      '  i, k: Integer;'#13#10'begin'#13#10'  i:= n;'#13#10'  k:= m;'#13#10'  if k > 1 then A[i]:= A[k] + 1;'#13#10 +
      'end;'#13#10#13#10'end.'#13#10;
    Fx.Put('src\Pc.pas', Src);
    FRec.Add('index exit 0', TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.Db]).ExitCode = 0, 'the scratch index failed');
    SetEnvironmentVariable(PChar(CSwitch), PChar('1'));
    try
      { 2.4 IDXEVID24: index-possibly-out-of-range is OFF by default and the cert profile opts it in, so the default run
        names it with --enable to compare like with like }
      var Full: TDLRunResult:= TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.Db, '--no-reindex', '--library-db', 'none', '--json', '--enable', CRule]);
      var Cert: TDLRunResult:= TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.Db, '--no-reindex', '--library-db', 'none', '--json', '--profile', 'cert']);
      FRec.Add('cert: reports the cert-labelled finding', Cert.StdOut.Contains('"rule": "' + CRule + '"'), 'finding lost under --profile cert: ' + Cert.StdOut);
      { findings unchanged: every rule the cert run names has the same count in the default run (and the cert run is not empty) }
      var Cc: string:= RuleCounts(Cert.StdOut);
      var Same: Boolean:= Cc <> '';
      for var Item: string in Cc.Split([';'], TStringSplitOptions.ExcludeEmpty) do
        if not RuleCounts(Full.StdOut).Contains(Item + ';') then Same:= False;
      FRec.Add('cert: same findings as the default run for its rules', Same, 'cert ' + Cc + ' vs default ' + RuleCounts(Full.StdOut));
      { the rules outside the profile were not asked for: the cert run skips requests; the default run, which keeps more, skips fewer }
      FRec.Add('cert: rule requests outside the profile are skipped', Dropped(Cert.StdErr) > 0, 'keep-filter line: ' + IntToStr(Dropped(Cert.StdErr)));
      FRec.Add('control: the default run drops fewer requests than cert', Dropped(Full.StdErr) < Dropped(Cert.StdErr), Format('default %d, cert %d', [Dropped(Full.StdErr), Dropped(Cert.StdErr)]));
    finally
      SetEnvironmentVariable(PChar(CSwitch), nil);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240ProfileCertTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240ProfileCertTest.V240ProfileCertCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V240ProfileCertCheck', ['index exit 0', 'cert: reports the cert-labelled finding',
    'cert: same findings as the default run for its rules', 'cert: rule requests outside the profile are skipped',
    'control: the default run drops fewer requests than cert']);
  TDUnitX.RegisterTestFixture(TDLTV240ProfileCertTest);

end.
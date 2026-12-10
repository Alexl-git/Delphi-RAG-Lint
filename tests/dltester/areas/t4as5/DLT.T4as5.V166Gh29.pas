unit DLT.T4as5.V166Gh29;

/// <summary>Twin of run_v166_GH29.ps1 (GitHub #29): `query find-callers --qname` answers by qualified name (implies --resolved, json rows carry target_qname) while a same-named method of another class is not counted, and the --help banner describes --resolved --name TClass.Method, the --qname usage and the context flags once.</summary>
/// <remarks>Same 10 checks as the runner, in the runner's order; every engine call is spawned. Category t4as5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v166_GH29.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as5')]
  TDLT4as5V166Gh29Test = class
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
    procedure T5Gh29Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.Process,
  DLT.T4as5.Common;

procedure TDLT4as5V166Gh29Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as5gh29');
  try
    Fx.Put('src\Ov2.pas', TT45.Ln(['unit Ov2;', '', 'interface', '', 'type', '  TFoo = class', '  public', '    procedure Bar;', '  end;', '', 'implementation', '',
      'procedure TFoo.Bar;', 'begin', 'end;', '', 'end.']));
    Fx.Put('src\Use.pas', TT45.Ln(['unit Use;', '', 'interface', '', 'uses Ov2;', '', 'type', '  TBaz = class', '  public', '    procedure Bar;', '  end;', '', 'procedure Run;', 'procedure Lonely;', '',
      'implementation', '', 'procedure TBaz.Bar;', 'begin', 'end;', '', 'procedure Lonely;', 'begin', 'end;', '', 'procedure Run;', 'var', '  F: TFoo;', '  Z: TBaz;', 'begin',
      '  F := TFoo.Create;', '  Z := TBaz.Create;', '  F.Bar;', '  Z.Bar;', 'end;', '', 'end.']));
    FRec.Add('index exits 0', TT45.Go(Fx, ['index', Fx.P('src'), '--db', Fx.Db]).ExitCode = 0, '');
    var R: TDLProcResult:= TT45.Go(Fx, ['query', 'find-callers', '--name', 'TFoo.Bar', '--resolved', '--db', Fx.Db]);
    FRec.Add('control: --name TFoo.Bar --resolved answers 1', (R.ExitCode = 0) and TT45.Rx(R.StdOut, '1 callers') and TT45.Rx(R.StdOut, 'Use\.Run'), R.StdOut);
    R:= TT45.Go(Fx, ['query', 'find-callers', '--qname', 'Ov2.TFoo.Bar', '--resolved', '--db', Fx.Db]);
    FRec.Add('--qname Ov2.TFoo.Bar --resolved answers 1', (R.ExitCode = 0) and TT45.Rx(R.StdOut, '1 callers') and TT45.Rx(R.StdOut, 'Use\.Run'), R.Both);
    R:= TT45.Go(Fx, ['query', 'find-callers', '--qname', 'Ov2.TFoo.Bar', '--db', Fx.Db]);
    FRec.Add('--qname alone implies --resolved (1 caller, not TBaz.Bar)', (R.ExitCode = 0) and TT45.Rx(R.StdOut, '1 callers') and not TT45.Rx(R.StdOut, 'TBaz'), R.Both);
    R:= TT45.Go(Fx, ['query', 'find-callers', '--qname', 'Ov2.TFoo.Bar', '--json', '--db', Fx.Db]);
    var J: TJSONValue:= TT45.Json(R.StdOut);
    try
      var One: Boolean:= False;
      if J is TJSONArray then
        One:= (TJSONArray(J).Count = 1) and (TJSONArray(J).Items[0].FindValue('target_qname') <> nil) and (TJSONArray(J).Items[0].FindValue('target_qname').Value = 'Ov2.TFoo.Bar')
      else if J <> nil then
        One:= (J.FindValue('target_qname') <> nil) and (J.FindValue('target_qname').Value = 'Ov2.TFoo.Bar');
      FRec.Add('--qname --json: one row, target Ov2.TFoo.Bar', One, R.StdOut);
    finally
      J.Free;
    end;
    var H: string:= TT45.Go(Fx, ['--help']).StdOut;
    FRec.Add('banner: no "silently returns 0"', not TT45.Rx(H, 'silently returns 0'), '');
    FRec.Add('banner: --resolved --name TClass.Method', TT45.Rx(H, '--resolved --name TClass\.Method'), '');
    FRec.Add('usage: find-callers lists --qname', TT45.Rx(H, 'query find-callers --qname'), '');
    var Ctx: string:= '';
    for var L: string in H.Replace(#13, '').Split([#10]) do
      if TT45.Rx(L, '^\s+drag-lint context\s') or TT45.Rx(L, '^\s+\[--max-callers N') then
        Ctx:= Ctx + (if Ctx = '' then '' else #10) + L;
    FRec.Add('context usage: --no-docs once', TRegEx.Matches(Ctx, '\[--no-docs\]', [roIgnoreCase]).Count = 1, Ctx);
    FRec.Add('context usage: --max-callers default 5', TT45.Rx(Ctx, 'max-callers N\]?[^\r\n]*default 5|--max-callers N \(default 5\)'), Ctx);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as5V166Gh29Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as5V166Gh29Test.T5Gh29Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5Gh29Check', ['index exits 0', 'control: --name TFoo.Bar --resolved answers 1', '--qname Ov2.TFoo.Bar --resolved answers 1',
    '--qname alone implies --resolved (1 caller, not TBaz.Bar)', '--qname --json: one row, target Ov2.TFoo.Bar', 'banner: no "silently returns 0"',
    'banner: --resolved --name TClass.Method', 'usage: find-callers lists --qname', 'context usage: --no-docs once', 'context usage: --max-callers default 5']);
  TDUnitX.RegisterTestFixture(TDLT4as5V166Gh29Test);

end.

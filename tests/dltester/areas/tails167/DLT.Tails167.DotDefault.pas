unit DLT.Tails167.DotDefault;

/// <summary>Pins the last step of the Graphviz dot.exe walk (1.67 TAILS167 row "SHARED_DOT_DEFAULT
/// Graphviz dev path hard-coded"): the Graphviz installer's %ProgramFiles% folder, with every %NAME%
/// part expanded from the environment.</summary>
/// <remarks>Positive control of tests\autotest\run_v167_dot_default_guard.ps1, which cannot redirect
/// %ProgramFiles% for a child process (Windows sets it at process start). Category tails167. The
/// tests change DRAGLINT_DOT, PATH and one private variable of THIS process and restore them.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>SHARED_DOT_DEFAULT and the %NAME% expansion of ResolveGraphvizDot.</summary>
  [TestFixture]
  [Category('tails167')]
  TDLTails167DotDefault = class
  public
    /// <summary>The shipped default is the installer's folder, not a developer machine's path.</summary>
    [Test] procedure SharedDefaultIsInstallerFolder;
    /// <summary>A %NAME% part is expanded: dot.exe under the variable's folder is the answer.</summary>
    [Test] procedure ExpandedDefaultIsTaken;
    /// <summary>An unset %NAME% stays as written: nothing is found and the message names it.</summary>
    [Test] procedure UnsetVariableStaysLiteral;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DRagLint.Charts.Tools,
  DLT.Temp;

const
  FIXTURE   = 'TDLTails167DotDefault';
  PF_VAR    = 'DLT_TAILS167_PF';
  UNSET_VAR = 'DLT_TAILS167_UNSET';

{ Sets AName to AValue; '' removes it. }
procedure SetOrClear(const AName, AValue: string);
begin
  if AValue = '' then SetEnvironmentVariable(PChar(AName), nil)
  else SetEnvironmentVariable(PChar(AName), PChar(AValue));
end;

type
  { Saves DRAGLINT_DOT, PATH and PF_VAR, clears the walk's earlier steps, restores on Free. }
  TEnvScope = class
  private
    FDot, FPath, FPf: string;
  public
    constructor Create(const APf: string);
    destructor Destroy; override;
  end;

constructor TEnvScope.Create(const APf: string);
begin
  inherited Create;
  FDot:= GetEnvironmentVariable(DOT_ENV_VAR);
  FPath:= GetEnvironmentVariable('PATH');
  FPf:= GetEnvironmentVariable(PF_VAR);
  SetOrClear(DOT_ENV_VAR, '');
  SetOrClear('PATH', TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32'));
  SetOrClear(PF_VAR, APf);
  SetOrClear(UNSET_VAR, '');
end;

destructor TEnvScope.Destroy;
begin
  SetOrClear(DOT_ENV_VAR, FDot);
  SetOrClear('PATH', FPath);
  SetOrClear(PF_VAR, FPf);
  inherited;
end;

procedure TDLTails167DotDefault.SharedDefaultIsInstallerFolder;
begin
  Assert.AreEqual('%ProgramFiles%\Graphviz\bin\dot.exe', SHARED_DOT_DEFAULT);
end;

procedure TDLTails167DotDefault.ExpandedDefaultIsTaken;
begin
  var Dir:= TDLTemp.NewTestDir(FIXTURE, 'ExpandedDefaultIsTaken');
  var Pf:= TPath.Combine(Dir, 'pf');
  var Dot:= TPath.Combine(Pf, 'Graphviz\bin\dot.exe');
  var Scripts:= TPath.Combine(Dir, 'charts\src');
  TDirectory.CreateDirectory(ExtractFileDir(Dot));
  TDirectory.CreateDirectory(Scripts);
  TFile.WriteAllText(Dot, 'not a real dot');
  var Env:= TEnvScope.Create(Pf);
  try
    Assert.AreEqual(Dot, ResolveGraphvizDot('', '', TPath.Combine(Dir, 'charts'), Scripts,
      '%' + PF_VAR + '%\Graphviz\bin\dot.exe'), 'the expanded last step');
  finally
    Env.Free;
  end;
end;

procedure TDLTails167DotDefault.UnsetVariableStaysLiteral;
begin
  var Dir:= TDLTemp.NewTestDir(FIXTURE, 'UnsetVariableStaysLiteral');
  var Scripts:= TPath.Combine(Dir, 'charts\src');
  TDirectory.CreateDirectory(Scripts);
  var Env:= TEnvScope.Create(Dir);
  try
    var Msg:= '';
    try
      ResolveGraphvizDot('', '', TPath.Combine(Dir, 'charts'), Scripts, '%' + UNSET_VAR + '%\bin\dot.exe');
    except
      on E: EChartsTool do Msg:= E.Message;
    end;
    Assert.IsTrue(Msg.Contains('%' + UNSET_VAR + '%\bin\dot.exe'), 'not found, the step named as written: ' + Msg);
  finally
    Env.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTails167DotDefault);

end.

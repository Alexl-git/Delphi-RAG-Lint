unit DLT.Idx169.NoUserDefaults;

/// <summary>1.69 lane EXT169-CFG: an engine copy can be told not to read a user-level
/// <c>.drag-lint.json</c> found by walking up from its working directory -- by the switch
/// --no-user-defaults, the environment variable DRAGLINT_NO_USER_DEFAULTS, or the copy-local
/// marker file drag-lint.no-user-defaults beside the exe.</summary>
/// <remarks>New test (no PowerShell runner). Category idx169. A private engine copy (its own
/// drag-lint.json WITHOUT ignoreLocalConfig) runs `rules` from a scratch folder holding a
/// harmless .drag-lint.json ("docs" key only). Positive control: without any of the three the
/// engine prints "(loaded defaults from &lt;that file&gt;)". Before the fix every lane engine copy
/// printed "(loaded defaults from C:\Projects\.drag-lint.json)", and --no-user-defaults was an
/// unknown argument (exit 3). The environment variable is set in THIS process around the one
/// child run that needs it (the child inherits it) and restored at once.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>--no-user-defaults / DRAGLINT_NO_USER_DEFAULTS / marker file isolate an engine copy.</summary>
  [TestFixture]
  [Category('idx169')]
  TDLIdx169NoUserDefaultsTest = class
  strict private
    FLocalConfig: string;
    FControlOut: string;
    FSwitch: string;
    FSwitchExit: Integer;
    FEnvOut: string;
    FEnvZeroOut: string;
    FMarkerOut: string;
  public
    /// <summary>Runs the five child runs once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Positive control: with nothing set the scratch .drag-lint.json IS loaded.</summary>
    [Test] procedure ControlLoadsLocalDefaults;
    /// <summary>--no-user-defaults is accepted (exit 0) and no defaults file is loaded.</summary>
    [Test] procedure SwitchSkipsLocalDefaults;
    /// <summary>DRAGLINT_NO_USER_DEFAULTS=1 skips the defaults file.</summary>
    [Test] procedure EnvSkipsLocalDefaults;
    /// <summary>DRAGLINT_NO_USER_DEFAULTS=0 is "off": the defaults file is loaded.</summary>
    [Test] procedure EnvZeroIsOff;
    /// <summary>The marker file beside the exe skips the defaults file.</summary>
    [Test] procedure MarkerSkipsLocalDefaults;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  Winapi.Windows,
  DLT.Process,
  DLT.T2c4.Common,
  DLT.T4e4.Common;

const
  LOADED = '(loaded defaults from ';
  ENV_NAME = 'DRAGLINT_NO_USER_DEFAULTS';
  MARKER_NAME = 'drag-lint.no-user-defaults';

{ Runs `rules` with ENV_NAME set to pValue for this one child, then restores the previous value. }
function RunWithEnv(const pExe, pCwd, pValue: string): string;
begin
  var Before: string:= GetEnvironmentVariable(ENV_NAME);
  SetEnvironmentVariable(PChar(ENV_NAME), PChar(pValue));
  try
    Result:= TT4.OutOf(pExe, pCwd, ['rules']);
  finally
    if Before = '' then SetEnvironmentVariable(PChar(ENV_NAME), nil)
    else SetEnvironmentVariable(PChar(ENV_NAME), PChar(Before));
  end;
end;

procedure TDLIdx169NoUserDefaultsTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('idx169nouserdefaults');
  try
    var Eng: string:= TT4.PrivateEngine(Fx, 'eng');
    Fx.Put('eng\drag-lint.json', '{ "settings": { "defaultPlatform": "Win32", "maxJobs": 1 }, "indexes": { "sections": [] } }');
    var Cwd: string:= Fx.P('work');
    TDirectory.CreateDirectory(Cwd);
    Fx.Put('work\.drag-lint.json', '{ "docs": { "allowBlankLineGap": 1 } }');
    FLocalConfig:= TPath.Combine(Cwd, '.drag-lint.json');

    var Before: string:= GetEnvironmentVariable(ENV_NAME);
    SetEnvironmentVariable(PChar(ENV_NAME), nil); { the control must not inherit a caller's setting }
    try
      FControlOut:= TT4.OutOf(Eng, Cwd, ['rules']);
      var R: TDLProcResult:= TDLProcess.Run(Eng, ['rules', '--no-user-defaults'], Cwd);
      FSwitch:= R.Both;
      FSwitchExit:= R.ExitCode;
    finally
      if Before <> '' then SetEnvironmentVariable(PChar(ENV_NAME), PChar(Before));
    end;
    FEnvOut:= RunWithEnv(Eng, Cwd, '1');
    FEnvZeroOut:= RunWithEnv(Eng, Cwd, '0');
    Fx.Put('eng\' + MARKER_NAME, '');
    FMarkerOut:= RunWithEnv(Eng, Cwd, '0');
  finally
    Fx.Free;
  end;
end;

procedure TDLIdx169NoUserDefaultsTest.ControlLoadsLocalDefaults;
begin
  Assert.IsTrue(FControlOut.Contains(LOADED + FLocalConfig), 'control did not load ' + FLocalConfig + ': ' + FControlOut);
end;

procedure TDLIdx169NoUserDefaultsTest.SwitchSkipsLocalDefaults;
begin
  Assert.AreEqual(0, FSwitchExit, '--no-user-defaults exit code: ' + FSwitch);
  Assert.IsFalse(FSwitch.Contains(LOADED), '--no-user-defaults still loaded defaults: ' + FSwitch);
end;

procedure TDLIdx169NoUserDefaultsTest.EnvSkipsLocalDefaults;
begin
  Assert.IsFalse(FEnvOut.Contains(LOADED), ENV_NAME + '=1 still loaded defaults: ' + FEnvOut);
end;

procedure TDLIdx169NoUserDefaultsTest.EnvZeroIsOff;
begin
  Assert.IsTrue(FEnvZeroOut.Contains(LOADED + FLocalConfig), ENV_NAME + '=0 skipped the defaults: ' + FEnvZeroOut);
end;

procedure TDLIdx169NoUserDefaultsTest.MarkerSkipsLocalDefaults;
begin
  Assert.IsFalse(FMarkerOut.Contains(LOADED), 'marker file beside the exe still loaded defaults: ' + FMarkerOut);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLIdx169NoUserDefaultsTest);

end.

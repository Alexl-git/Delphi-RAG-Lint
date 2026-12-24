unit DLT.V250exepathreset25.ExePath;

/// <summary>EXEPATHRESET25: the plugin's ExePath setting is the user's choice. A save that carries the default (a record
/// built from DefaultSettings, as a shutdown save does when the key could not be read) must not overwrite a specific
/// engine; an empty stored value reads as the default; an explicit different path still wins.</summary>
/// <remarks>The test borrows the plugin's registry value: Setup keeps the RAW stored ExePath, TearDown puts it back.
/// Category v250exepathreset25.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Round trips of the ExePath setting through SaveSettings / LoadSettings.</summary>
  [TestFixture]
  [Category('v250exepathreset25')]
  TDLV250ExePathResetTest = class
  strict private
    FHad: Boolean;
    FKept: string;
  public
    /// <summary>Keeps the raw stored value.</summary>
    [Setup] procedure Setup;
    /// <summary>Puts the raw stored value back.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A custom path survives a save of the default record (the shutdown save).</summary>
    [Test] procedure CustomPathSurvivesDefaultSave;
    /// <summary>A custom path survives a read-modify-write save and is returned exactly.</summary>
    [Test] procedure CustomPathSurvivesLoadSave;
    /// <summary>An empty stored value reads as the default engine name.</summary>
    [Test] procedure EmptyStoredValueReadsAsDefault;
    /// <summary>No stored value: the default is stored and read back.</summary>
    [Test] procedure NoValueGetsDefault;
    /// <summary>A different explicit path replaces the stored one (positive control).</summary>
    [Test] procedure ExplicitNewPathWins;
  end;

implementation

uses
  System.SysUtils,
  System.Win.Registry,
  Winapi.Windows,
  DragLint.Plugin.Settings;

const
  KEY_PATH = 'Software\drag-lint\DelphiPlugin';
  CUSTOM_A = 'C:\Custom Engine\v2\drag-lint.exe';  // dl:ok hardcoded-absolute-path@844b -- REVIEWED 2026-12-23 EXEPATHRESET25: inert registry string, never opened
  CUSTOM_B = 'C:\Other\drag-lint-x.exe';  // dl:ok hardcoded-absolute-path@0f21 -- REVIEWED 2026-12-23 EXEPATHRESET25: inert registry string, never opened

procedure PutRaw(const pValue: string);
var
  Reg: TRegistry;
begin
  Reg:= TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    Reg.OpenKey(KEY_PATH, True);
    try
      Reg.WriteString('ExePath', pValue);
    finally
      Reg.CloseKey;
    end;
  finally
    Reg.Free;
  end;
end;

procedure TDLV250ExePathResetTest.Setup;
var
  Reg: TRegistry;
begin
  FHad:= False;
  FKept:= '';
  Reg:= TRegistry.Create(KEY_READ);
  try
    Reg.RootKey:= HKEY_CURRENT_USER;
    if Reg.OpenKeyReadOnly(KEY_PATH) then
    try
      FHad:= Reg.ValueExists('ExePath');
      if FHad then FKept:= Reg.ReadString('ExePath');
    finally
      Reg.CloseKey;
    end;
  finally
    Reg.Free;
  end;
end;

procedure TDLV250ExePathResetTest.TearDown;
var
  Reg: TRegistry;
begin
  if FHad then PutRaw(FKept)
  else
  begin
    Reg:= TRegistry.Create(KEY_READ or KEY_WRITE);
    try
      Reg.RootKey:= HKEY_CURRENT_USER;
      if Reg.OpenKey(KEY_PATH, False) then
      try
        if Reg.ValueExists('ExePath') then Reg.DeleteValue('ExePath');
      finally
        Reg.CloseKey;
      end;
    finally
      Reg.Free;
    end;
  end;
end;

procedure TDLV250ExePathResetTest.CustomPathSurvivesDefaultSave;
begin
  PutRaw(CUSTOM_A);
  Assert.AreEqual(CUSTOM_A, LoadSettings.ExePath, 'precondition: the custom path reads back (positive control)');
  SaveSettings(DefaultSettings);
  Assert.AreEqual(CUSTOM_A, LoadSettings.ExePath, 'a default save did not replace the user''s engine');
end;

procedure TDLV250ExePathResetTest.CustomPathSurvivesLoadSave;
begin
  PutRaw(CUSTOM_A);
  SaveSettings(LoadSettings);
  Assert.AreEqual(CUSTOM_A, LoadSettings.ExePath, 'read-modify-write keeps the path exactly');
end;

procedure TDLV250ExePathResetTest.EmptyStoredValueReadsAsDefault;
begin
  PutRaw('');
  Assert.AreNotEqual('', LoadSettings.ExePath, 'an empty value is no choice');
  Assert.IsTrue(LoadSettings.ExePath.EndsWith('drag-lint.exe', True), 'the default engine name');
end;

procedure TDLV250ExePathResetTest.NoValueGetsDefault;
begin
  PutRaw('');
  SaveSettings(DefaultSettings);
  Assert.IsTrue(LoadSettings.ExePath.EndsWith('drag-lint.exe', True), 'the default is applied when nothing is stored');
end;

procedure TDLV250ExePathResetTest.ExplicitNewPathWins;
var
  S: TDragLintSettings;
begin
  PutRaw(CUSTOM_A);
  S:= LoadSettings;
  S.ExePath:= CUSTOM_B;
  SaveSettings(S);
  Assert.AreEqual(CUSTOM_B, LoadSettings.ExePath, 'an explicit different path is stored');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV250ExePathResetTest);

end.
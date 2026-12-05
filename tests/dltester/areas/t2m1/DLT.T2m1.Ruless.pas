unit DLT.T2m1.Ruless;

/// <summary>Twin of run_v156_RULESS.ps1: three small rule gaps: implicit-package-import is ON in the catalogue and the wiki agrees (G70); unit-used-by-no-unit is DI aware (G61); side-effect-in-short-circuit on an or-accumulator and a field write (G64), each with positive controls.</summary>
/// <remarks>Same expectations as the runner. The engine runs in-process (TDLEngine), stdout only. Scratch folders come from TC4Fx. Category t2m1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v156_RULESS.ps1 twin.</summary>
  [TestFixture]
  [Category('t2m1')]
  TDLT2m1RulessTest = class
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
    procedure M1RulessCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  System.IOUtils,
  System.JSON,
  DLT.Paths;

/// <summary>Number of entries equal to the text (case-insensitive).</summary>
function Count(const pList: TArray<string>; const pItem: string): Integer;
begin
  Result:= 0;
  for var S: string in pList do
    if SameText(S, pItem) then
      Inc(Result);
end;

/// <summary>Whether the list holds the number.</summary>
function Has(const pList: TArray<Integer>; pValue: Integer): Boolean;
begin
  Result:= False;
  for var N: Integer in pList do
    if N = pValue then
      Exit(True);
end;

/// <summary>1-based number of the first line that contains the text; 0 when none does.</summary>
function LineWith(const pLines: TArray<string>; const pNeedle: string): Integer;
begin
  Result:= 0;
  for var I: Integer:= 0 to High(pLines) do
    if pLines[I].Contains(pNeedle) then
      Exit(I + 1);
end;
procedure TDLT2m1RulessTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2mruless');
  try
    // G70
    var Cat: TJSONValue:= TJSONObject.ParseJSONValue(TTwinKit.Eng(Fx, ['rules', '--json']).StdOut);
    var Enabled: Boolean:= False;
    try
      if Cat <> nil then
        for var R: TJSONValue in Cat.GetValue<TJSONArray>('rules') do
          if R.GetValue<string>('id', '') = 'implicit-package-import' then
            Enabled:= R.GetValue<Boolean>('default_enabled', False);
    finally
      Cat.Free;
    end;
    FRec.Add('G70a catalogue: implicit-package-import exists, default ON', Enabled, 'missing or default off');
    var Row: string:= '';
    for var Ln: string in TFile.ReadAllLines(TDLPaths.Repo('docs\wiki\compiler-messages.md')) do
      if Ln.StartsWith('| `implicit-package-import`') then
        Row:= Row + ' ' + Ln;
    FRec.Add('G70b wiki row exists', Row <> '', 'no row');
    FRec.Add('G70c wiki does not call a catalogue rule refused', (Row <> '') and not Row.Contains('Refused as a rule', True), Row);

    Fx.CopyFixture('tests\fixtures\v156\RULESS\app', 'app');
    var Dproj: string:= Fx.P('app\App.dproj');
    FRec.Add('index exit 0', TTwinKit.Eng(Fx, ['index', '--project', Dproj, '--db', Fx.Db]).ExitCode = 0, 'the scratch index failed');
    // G61
    var U: TArray<string>:= nil;
    for var F: TTwinFind in TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--project', Dproj, '--rule', 'unit-used-by-no-unit']) do
      if F.Rule = 'unit-used-by-no-unit' then
        U:= U + [TPath.GetFileNameWithoutExtension(F.FileName)];
    FRec.Add('G61a positive control: UDeadUnit fires', Count(U, 'UDeadUnit') = 1, TTwinKit.Join(U));
    FRec.Add('G61b UConfig (DI registrar) is silent', Count(U, 'UConfig') = 0, TTwinKit.Join(U));
    FRec.Add('G61c UUsed / UFoo / UChain are silent', Count(U, 'UUsed') + Count(U, 'UFoo') + Count(U, 'UChain') = 0, TTwinKit.Join(U));
    var Off: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--project', Dproj, '--rule', 'unit-used-by-no-unit', '--disable', 'unit-used-by-no-unit']);
    FRec.Add('G61d positive control: --disable silences the rule', Length(TTwinKit.RulePrefix(Off, 'unit-used-by-no-unit')) = 0, 'still fires');
    // G64
    var Rid: string:= 'side-effect-in-short-circuit';
    var Lines: TArray<string>:= TFile.ReadAllLines(Fx.P('app\UChain.pas'));
    var Hit: TArray<Integer>:= nil;
    for var F: TTwinFind in TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--project', Dproj, '--rule', Rid, '--enable', Rid]) do
      if F.Rule = Rid then
        Hit:= Hit + [F.Line];
    var T1: Integer:= LineWith(Lines, 'RS-TRIGGER-1');
    var T2: Integer:= LineWith(Lines, 'RS-TRIGGER-2');
    var C3: Integer:= LineWith(Lines, 'RS-CONTROL-3');
    FRec.Add('G64a RS-TRIGGER-1 (free function or-accumulator) fires', (T1 > 0) and Has(Hit, T1), 'line ' + IntToStr(T1));
    FRec.Add('G64c RS-CONTROL-3 (and-accumulator, FP-ORM3C) is silent', (C3 > 0) and not Has(Hit, C3), 'line ' + IntToStr(C3));
    FRec.Add('G64b RS-TRIGGER-2 (method writing a field) fires', (T2 > 0) and Has(Hit, T2), 'line ' + IntToStr(T2));
    var GOff: TArray<TTwinFind>:= TTwinKit.Lint(Fx, ['lint-all', '--db', Fx.Db, '--project', Dproj, '--rule', Rid, '--enable', Rid, '--disable', Rid]);
    FRec.Add('G64e positive control: --disable silences the rule', Length(TTwinKit.RulePrefix(GOff, Rid)) = 0, 'still fires');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2m1RulessTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2m1RulessTest.M1RulessCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('M1RulessCheck', ['G70a catalogue: implicit-package-import exists, default ON', 'G70b wiki row exists', 'G70c wiki does not call a catalogue rule refused', 'index exit 0', 'G61a positive control: UDeadUnit fires', 'G61b UConfig (DI registrar) is silent', 'G61c UUsed / UFoo / UChain are silent', 'G61d positive control: --disable silences the rule', 'G64a RS-TRIGGER-1 (free function or-accumulator) fires', 'G64c RS-CONTROL-3 (and-accumulator, FP-ORM3C) is silent', 'G64b RS-TRIGGER-2 (method writing a field) fires', 'G64e positive control: --disable silences the rule']);
  TDUnitX.RegisterTestFixture(TDLT2m1RulessTest);

end.
unit DLT.V170console.Commands;

/// <summary>features\generated\console-commands.json against the console's model and the real engine.</summary>
/// <remarks>The generator and its parser are tested by src\tools\featuregen\tests; here the committed file must fill
/// TDLCommandForm / TDLParam and must name every verb the engine's --help prints. Category v170console.</remarks>

interface

uses
  DUnitX.TestFramework,
  DRagLint.Console.Model;

type
  /// <summary>The committed command data of the DL Console.</summary>
  [TestFixture]
  [Category('v170console')]
  TDLTV170ConsoleCommandsTest = class
  strict private
    FForms: TArray<TDLCommandForm>;
    function FormsOf(const pWords: string): TArray<TDLCommandForm>;
  public
    /// <summary>Loads console-commands.json into the console's own records.</summary>
    [Setup] procedure Setup;
    /// <summary>Every member of the contract is filled; the loaded form builds the command line.</summary>
    [Test] procedure Json_FillsTheContract;
    /// <summary>Two commands the help once hid inside other lines have their own forms.</summary>
    [Test] procedure Json_HasTheOnceHiddenCommands;
    /// <summary>Guard: every verb of the real --help, with every flag of its usage, is in the file.</summary>
    [Test] procedure RealHelp_EveryVerbAndFlagIsInTheFile;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process;

const
  COMMANDS_FILE = 'features\generated\console-commands.json';
  KIND_NAMES: array[TDLParamKind] of string = ('switch', 'value', 'enum', 'int', 'path-file', 'path-dir', 'db');
  MIN_FORMS = 250;  // 264 with 1.69.0
  { The console's help parser reads `settings list|get|set|unset` as one command; the file holds one per sub-verb. }
  MERGED: array[0..3] of string = ('settings list get set unset', 'rules disable enable', 'ai-credential set clear status' { 2.2 AIDESC2 },
    'run-order start end' { 2.14 STARTEND314 });
  { ... and takes this one, quoted in the prose of convert-apply, for a flag. The verb has no such flag. }
  PROSE_FLAG = 'convert-apply --resolve-only';

function Text(pObj: TJSONValue; const pName: string): string;
begin
  Result := '';
  pObj.TryGetValue<string>(pName, Result);
end;

function Flag(pObj: TJSONValue; const pName: string): Boolean;
begin
  Result := False;
  pObj.TryGetValue<Boolean>(pName, Result);
end;

function LoadParam(pObj: TJSONValue): TDLParam;
var
  Choices: TJSONArray;
  Kind: Integer;
begin
  Result := Default(TDLParam);
  Result.Flag := Text(pObj, 'name');
  Result.Arg := Text(pObj, 'arg');
  Kind := IndexStr(Text(pObj, 'kind'), KIND_NAMES);
  Assert.IsTrue(Kind >= 0, 'unknown kind: ' + pObj.ToString);
  Result.Kind := TDLParamKind(Kind);
  if pObj.TryGetValue<TJSONArray>('values', Choices) then
    for var Choice: TJSONValue in Choices do
      Result.Choices := Result.Choices + [Choice.Value];
  Result.Optional := not Flag(pObj, 'required');
  Result.Alternative := Flag(pObj, 'alternative');
  Result.Repeatable := Flag(pObj, 'repeatable');
end;

function LoadForm(pObj: TJSONValue): TDLCommandForm;
begin
  Result := Default(TDLCommandForm);
  Result.Words := Text(pObj, 'verb');
  Result.Usage := Text(pObj, 'usage');
  Result.Help := Text(pObj, 'summary');
  for var Param: TJSONValue in pObj.GetValue<TJSONArray>('params') do
    Result.Params := Result.Params + [LoadParam(Param)];
end;

procedure TDLTV170ConsoleCommandsTest.Setup;
var
  Root: TJSONValue;
begin
  FForms := nil;
  Root := TJSONObject.ParseJSONValue(TFile.ReadAllText(TDLPaths.Repo(COMMANDS_FILE), TEncoding.ASCII));
  try
    for var Command: TJSONValue in Root.GetValue<TJSONArray>('verbs') do
      FForms := FForms + [LoadForm(Command)];
  finally
    Root.Free;
  end;
end;

function TDLTV170ConsoleCommandsTest.FormsOf(const pWords: string): TArray<TDLCommandForm>;
begin
  Result := nil;
  for var Form: TDLCommandForm in FForms do
    if Form.Words = pWords then
      Result := Result + [Form];
end;

procedure TDLTV170ConsoleCommandsTest.Json_FillsTheContract;
begin
  Assert.IsTrue(Length(FForms) >= MIN_FORMS, Format('%d commands', [Length(FForms)]));
  for var Form: TDLCommandForm in FForms do
  begin
    Assert.IsTrue((Form.Words <> '') and Form.Usage.StartsWith(Form.Words), 'usage of ' + Form.Words);
    for var Param: TDLParam in Form.Params do
    begin
      Assert.IsTrue((Param.Flag <> '') or (Param.Arg <> ''), 'a parameter without a name: ' + Form.Words);
      Assert.AreEqual(Param.Kind = pkEnum, Param.Choices <> nil, Form.Words + ' ' + Param.Caption + ': a choice has choices');
      Assert.AreEqual(Param.Kind = pkSwitch, (Param.Arg = '') and (Param.Kind <> pkDb), Form.Words + ' ' + Param.Caption + ': only a flag has no argument');
    end;
  end;
end;

procedure TDLTV170ConsoleCommandsTest.Json_HasTheOnceHiddenCommands;
var
  Purge, Todos: TArray<TDLCommandForm>;
begin
  Purge := FormsOf('repo backup purge');
  Assert.AreEqual(1, Integer(Length(Purge)), 'repo backup purge');
  Assert.AreEqual('repo backup purge --keep 3', BuildArgs(Purge[0], ['3']));
  Assert.IsTrue(Purge[0].IndexOf('--apply') > 0, 'purge --apply');
  Todos := FormsOf('todos');
  Assert.AreEqual(1, Integer(Length(Todos)), 'todos');
  Assert.AreEqual('todos src --json', BuildArgs(Todos[0], ['src', '1']));
end;

procedure TDLTV170ConsoleCommandsTest.RealHelp_EveryVerbAndFlagIsInTheFile;
var
  Forms: TArray<TDLCommandForm>;
  Known, Missing: string;
begin
  Missing := '';
  for var Live: TDLCommandForm in ParseEngineHelp(TDLProcess.Run(TDLPaths.EngineExe, ['--help']).StdOut) do
  begin
    if MatchStr(Live.Words, MERGED) then
      Continue;
    Forms := FormsOf(Live.Words);
    if Forms = nil then
      Missing := Missing + Live.Words + '; ';
    Known := ' ';
    for var Form: TDLCommandForm in Forms do
      for var Param: TDLParam in Form.Params do
        Known := Known + Param.Flag + ' ';
    if Forms <> nil then
      for var Param: TDLParam in Live.Params do
        if (Param.Flag <> '') and not Known.Contains(' ' + Param.Flag + ' ')
          and (Live.Words + ' ' + Param.Flag <> PROSE_FLAG) then
          Missing := Missing + Live.Words + ' ' + Param.Flag + '; ';
  end;
  Assert.AreEqual('', Missing, 'in --help but not in ' + COMMANDS_FILE + ' (run featuregen build --all)');
  Assert.IsTrue((FormsOf('settings set') <> nil) and (FormsOf('rules enable') <> nil) and (FormsOf('ai-credential status') <> nil)
    and (FormsOf('run-order start') <> nil) and (FormsOf('run-order end') <> nil), 'the sub-verbs of a merged line');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV170ConsoleCommandsTest);

end.

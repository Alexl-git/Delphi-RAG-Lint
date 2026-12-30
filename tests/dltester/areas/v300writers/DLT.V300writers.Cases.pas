unit DLT.V300writers.Cases;

/// <summary>2.10 R5: writing commands DLT.V290encproof.Cases has no case for: the writers of the field repository.</summary>
/// <remarks>All of them work from one text export of a repository, tests\fixtures\v300\writers\orders.txt; its event code holds the word
/// of the proof, so text outside ASCII also comes out of the repository into a unit.</remarks>

interface

uses
  DLT.V290encproof.Core;

/// <summary>The cases, each named as its writer is in the catalogue.</summary>
/// <param name="pRepo">Root of the repository.</param>
/// <returns>The cases.</returns>
function WriterCases(const pRepo: string): TArray<TEncCase>;

/// <summary>Fixes without a folder in tests\autofix\fixtures: one unit of another test for each, listed in
/// tests\fixtures\v300\writers\fixes.tsv.</summary>
/// <param name="pRepo">Root of the repository.</param>
/// <returns>The cases, named `fix:<rule>`.</returns>
function MoreFixCases(const pRepo: string): TArray<TEncCase>;

/// <summary>The AI lines of a described chart, written into a comment block.</summary>
/// <returns>The case.</returns>
/// <remarks>The engine must run with the APPDATA of WriteAiSettings, else it refuses.</remarks>
function RemarkCase: TEncCase;

/// <summary>Writes settings that allow AI descriptions; no endpoint is ever asked.</summary>
/// <param name="pAppData">A scratch folder to be used as APPDATA.</param>
procedure WriteAiSettings(const pAppData: string);

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.Hash,
  System.IOUtils,
  System.Generics.Collections,
  DLT.V290encproof.Cases;

const
  EXPORT_NAME = 'orders.txt';
  { the same repository with one column under another name }
  EXPORT_NEXT = 'orders2.txt';
  FILL = 'repo|restore|--repo|{D}\r.dlrepo|--in|{D}\' + EXPORT_NAME;
  FILL_NEXT = 'repo|restore|--repo|{D}\r2.dlrepo|--in|{D}\' + EXPORT_NEXT;
  REPO = '|--repo|{D}\r.dlrepo|--apply';
  REPO_NEXT = '|--repo|{D}\r2.dlrepo|--apply|--no-backup|--no-manifest';
  YADF_EXE = 'C:\Projects\YADF\Win64\Release\EXE\YADF.exe';  // dl:ok hardcoded-absolute-path@7b28 -- the fixed YADF build path of this machine, as in DLT.T4fs18.FormatVerbGuard
  FORMAT_PAS = 'unit FmtU; // ' + ENC_WORD + #13#10#13#10'interface'#13#10#13#10'function Twice(const A:Integer):Integer;'#13#10#13#10'implementation'#13#10#13#10 +
    'function Twice(const A:Integer):Integer;'#13#10'begin'#13#10'Writeln(''' + ENC_WORD + '''); { ' + ENC_WORD + ' } Result:=A*2; // ' + ENC_WORD + #13#10'end;'#13#10#13#10'end.'#13#10;
  REPORT_CSV = 'Who writes this field (drag-lint report who-writes) for Unit1.TForm1.FCount, asked on 2026-10-10 14:32, engine 1.27.0.'#13#10 +
    'COMMAND who-writes -Target "Unit1.TForm1.FCount" -Project "C:\P\App.dproj" -Depth 3'#13#10'CHART who-writes Unit1.TForm1.FCount -- 1 write sites / 1 routines'#13#10 +
    '  TForm1.FormShow @Unit1.pas:40 -- ' + ENC_WORD + ' -Target "x"'#13#10;
  BASE_PAS = 'unit BaseU; // ' + ENC_WORD + #13#10#13#10'interface'#13#10#13#10'/// <summary>Makes ' + ENC_WORD + '.</summary>'#13#10'procedure Target; // ' + ENC_WORD + #13#10#13#10'procedure Idle;'#13#10#13#10 +
    'implementation'#13#10#13#10'procedure Target;'#13#10'begin'#13#10'end; // ' + ENC_WORD + #13#10#13#10'procedure Idle;'#13#10'begin'#13#10'end;'#13#10#13#10'end.'#13#10;
  CALL_PAS = 'unit CallU;'#13#10#13#10'interface'#13#10#13#10'procedure One;'#13#10#13#10'procedure Two;'#13#10#13#10'implementation'#13#10#13#10'uses'#13#10'  BaseU;'#13#10#13#10 +
    'procedure One;'#13#10'begin'#13#10'  Target;'#13#10'end;'#13#10#13#10'procedure Two;'#13#10'begin'#13#10'  Idle;'#13#10'end;'#13#10#13#10'end.'#13#10;
  { a line starting with < as the last argument: the engine reads that file from its standard input }
  MCP_ASK = '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}'#13#10 +
    '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"rename_symbol","arguments":{"qname":"BaseU.Target","to":"Renamed","dry_run":false}}}'#13#10;
  { the button is too narrow for its text; that text has no word, because its width decides how far the button grows }
  CUT_PAS = 'unit CutU; // ' + ENC_WORD + #13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, Vcl.Forms, Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TCutForm = class(TForm)'#13#10 +
    '    Edit1: TEdit;'#13#10'    Button1: TButton;'#13#10'    Edit2: TEdit;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  CUT_DFM = 'object CutForm: TCutForm'#13#10'  Caption = ''' + ENC_WORD + ' main'''#13#10'  ClientHeight = 200'#13#10'  ClientWidth = 400'#13#10'  Font.Height = -12'#13#10'  Font.Name = ''Segoe UI'''#13#10'  TextHeight = 15'#13#10 +
    '  object Edit1: TEdit'#13#10'    Left = 16'#13#10'    Top = 16'#13#10'    Width = 121'#13#10'    Height = 23'#13#10'    Hint = ''' + ENC_WORD + ' before'''#13#10'  end'#13#10 +
    '  object Button1: TButton'#13#10'    Left = 16'#13#10'    Top = 80'#13#10'    Hint = ''' + ENC_WORD + ' here'''#13#10'    Width = 60'#13#10'    Height = 25'#13#10'    Caption = ''A text that is cut off'''#13#10'  end'#13#10 +
    '  object Edit2: TEdit'#13#10'    Left = 16'#13#10'    Top = 140'#13#10'    Width = 121'#13#10'    Height = 23'#13#10'    Hint = ''behind ' + ENC_WORD + ''''#13#10'  end'#13#10'end'#13#10;
  REALIGN = 'form-realign|--db|{D}\p.sqlite|--library-db|{D}\lib.sqlite';
  { a white field; code gives it the same white again }
  WHITE_PAS = 'unit WhiteU; // ' + ENC_WORD + #13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, Vcl.Graphics, Vcl.Forms, Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TWhiteForm = class(TForm)'#13#10 +
    '    Edit1: TEdit;'#13#10'    procedure Clear;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'procedure TWhiteForm.Clear; // ' + ENC_WORD + #13#10'begin'#13#10 +
    '  Edit1.Hint:= ''' + ENC_WORD + ' clWhite'';'#13#10'  Edit1.Color:= clWhite; // ' + ENC_WORD + #13#10'end;'#13#10#13#10'end.'#13#10;
  WHITE_DFM = 'object WhiteForm: TWhiteForm'#13#10'  Caption = ''' + ENC_WORD + ' main'''#13#10'  ClientHeight = 200'#13#10'  ClientWidth = 400'#13#10 +
    '  object Edit1: TEdit'#13#10'    Left = 16'#13#10'    Top = 16'#13#10'    Width = 121'#13#10'    Height = 23'#13#10'    Hint = ''' + ENC_WORD + ' before'''#13#10'    Color = clWhite'#13#10'    TabOrder = 0'#13#10'  end'#13#10'end'#13#10;
  COLOURS = 'form-colours|--db|{D}\p.sqlite|--library-db|{D}\lib.sqlite';
  { a group box with two controls, one with the font of the box, is taken off the form; its field has no comment, which would be lost and is refused }
  BOX_PAS = 'unit BoxU; // ' + ENC_WORD + #13#10#13#10'interface'#13#10#13#10'uses'#13#10'  System.Classes, Vcl.Forms, Vcl.StdCtrls;'#13#10#13#10'type'#13#10'  TBoxForm = class(TForm)'#13#10 +
    '    Frame: TGroupBox;'#13#10'    Edit1: TEdit; // ' + ENC_WORD + #13#10'    Button1: TButton;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'{$R *.dfm}'#13#10#13#10'end.'#13#10;
  BOX_DFM = 'object BoxForm: TBoxForm'#13#10'  Caption = ''' + ENC_WORD + ' main'''#13#10'  ClientHeight = 200'#13#10'  ClientWidth = 400'#13#10 +
    '  object Frame: TGroupBox'#13#10'    Left = 16'#13#10'    Top = 16'#13#10'    Width = 200'#13#10'    Height = 120'#13#10'    TabOrder = 0'#13#10 +
    '    object Edit1: TEdit'#13#10'      Left = 8'#13#10'      Top = 24'#13#10'      Width = 121'#13#10'      Height = 23'#13#10'      TabOrder = 0'#13#10'      Text = ''' + ENC_WORD + ' inside'''#13#10'    end'#13#10 +
    '    object Button1: TButton'#13#10'      Left = 8'#13#10'      Top = 64'#13#10'      Width = 75'#13#10'      Height = 25'#13#10'      Anchors = [akTop, akRight]'#13#10'      Caption = ''' + ENC_WORD + ''''#13#10 +
    '      TabOrder = 1'#13#10'    end'#13#10'  end'#13#10'end'#13#10;
  REMOVE_BOX = 'form-remove-container|--db|{D}\p.sqlite|--library-db|{D}\lib.sqlite';
  INDEX_DB = 'index|{D}|--db|{D}\p.sqlite|--library-db|none';
  FACTS = '{"schema": "dl-chart-facts/2", "question": "what-calls", "target": {"id": "n0", "qname": "BaseU.Target"}}';
  GEN_ORM = 'repo|gen-orm|--code-dir|{D}|--no-manifest|--no-backup' + REPO;

type
  TFiles = TArray<TPair<string, string>>;

function Loaded(const pPath: string): string;
begin
  Result:= TEncoding.ANSI.GetString(TFile.ReadAllBytes(pPath)).Replace(#13#10, #10).Replace(#10, #13#10);
end;

function WriterCases(const pRepo: string): TArray<TEncCase>;
var
  Cases: TArray<TEncCase>;
  Stored: TFiles;

  { the forms and units of a fixture folder beside the repository; a program there is only for its own test }
  function Form(const pFolder: string): TFiles;
  begin
    Result:= Stored;
    for var F: string in TDirectory.GetFiles(TPath.Combine(pRepo, 'tests\fixtures\fieldrepo\' + pFolder)) do
      if MatchText(ExtractFileExt(F), ['.pas', '.dfm']) then Result:= Result + [TPair<string, string>.Create(ExtractFileName(F), Loaded(F))];
  end;

  { files of another test, below tests }
  function FolderOf(const pFolder: string; const pNames: TArray<string>): TFiles;
  begin
    Result:= nil;
    for var N: string in pNames do Result:= Result + [TPair<string, string>.Create(N, Loaded(TPath.Combine(pRepo, 'tests\' + pFolder + '\' + N)))];
  end;

  procedure Add(const pName: string; const pFiles: TFiles; const pSteps: TArray<string>);
  begin
    var C: TEncCase:= Default(TEncCase);
    C.Name := pName;
    C.Files:= pFiles;
    C.Steps:= pSteps;
    Cases:= Cases + [C];
  end;

begin
  Cases:= nil;
  var Text: string:= Loaded(TPath.Combine(pRepo, 'tests\fixtures\v300\writers\' + EXPORT_NAME));
  Stored:= [TPair<string, string>.Create(EXPORT_NAME, Text), TPair<string, string>.Create(EXPORT_NEXT, Text.Replace('ORDERS|REFNO]', 'ORDERS|REFNR]'))];
  Add('repo gen-handlers', Form('handlers'), [FILL, 'repo|gen-handlers|--dfm|{D}\uGen.dfm' + REPO]);
  Add('repo gen-calc', Form('handlers'), [FILL, 'repo|gen-calc|--dfm|{D}\uGen.dfm' + REPO]);
  Add('repo gen-maxlen', Form('handlers'), [FILL, 'repo|gen-maxlen|--code-dir|{D}' + REPO]);
  Add('repo renumber-regions', Form('handlers'), [FILL, 'repo|renumber-regions|--code-dir|{D}' + REPO]);
  Add('repo write-dfm', Form('handlers'), [FILL, 'repo|write-dfm|--dfm|{D}\uGen.dfm|--direction|repo-to-dfm|--dataset|memOrders|--names|all' + REPO]);
  Add('repo gen-events', Form('eventgen'), [FILL, 'repo|gen-events|--dfm|{D}\uEventGen.dfm|--to|tvOrders' + REPO]);
  Add('repo write-grid', Form('eventgen'), [FILL, 'repo|write-grid|--dfm|{D}\uEventGen.dfm|--to|bvOrders' + REPO]);
  Add('repo copy-grid', Form('gridcopy'), [FILL, 'repo|copy-grid|--dfm|{D}\uCopy.dfm|--from|tvMain|--to|bvMain' + REPO]);
  Add('repo update-orm', Stored, [FILL, FILL_NEXT, GEN_ORM, '!seed|?ORDERS.PAS', 'repo|update-orm|--code-dir|{D}' + REPO_NEXT]);
  Add('repo adopt-regions', Stored, [FILL, FILL_NEXT, GEN_ORM, '!seed|?ORDERS.PAS', 'repo|adopt-regions|--code-dir|{D}' + REPO.Replace('r.dlrepo', 'r.dlrepo|--no-backup|--no-manifest')]);
  { no word in these units: the commands that record a run refuse text outside ASCII, so no recorded unit has any }
  Add('repo restore --run', Stored, [FILL, FILL_NEXT, GEN_ORM, 'repo|update-orm|--code-dir|{D}|--repo|{D}\r2.dlrepo|--apply|--no-backup|--run-dir|{D}\runs', 'repo|restore|--run|{RUN}|--apply']);
  Add('repo upgrade-orm-headers', FolderOf('dltester\areas\v240ormgen24\fixture', ['uORMGEN24.PAS', 'iORMGEN24.PAS', 'ormgen24.sql']), ['repo|init|--repo|{D}\r.dlrepo',
    'repo|seed-fb|--ddl|{D}\ormgen24.sql' + REPO, 'repo|upgrade-orm-headers|--code-dir|{D}|--no-backup|--no-manifest' + REPO]);
  Add('repo gen-param-array', FolderOf('fieldrepo\paramarray\proj', ['uFolders.pas', 'uFolders.dfm', 'uTestHelper.pas', 'uTestHelper.dfm', 'PaDemo.dpr', 'PaDemo.dproj']),
    ['repo|gen-param-array|--project|{D}\PaDemo.dproj|--all|--platform|win64|--apply|--no-backup']);
  Add('migrate-reports', [TPair<string, string>.Create('report.txt', REPORT_CSV)], ['migrate-reports|{D}\report.txt']);
  Add('mcp rename_symbol', [TPair<string, string>.Create('BaseU.pas', BASE_PAS), TPair<string, string>.Create('CallU.pas', CALL_PAS), TPair<string, string>.Create('ask.jsonl', MCP_ASK)],
    [INDEX_DB, 'serve|--db|{D}\p.sqlite|<{D}\ask.jsonl']);
  Add('format', [TPair<string, string>.Create('FmtU.pas', FORMAT_PAS)], ['format|{D}\FmtU.pas|--yadf-path|' + YADF_EXE]);
  { 2.12 FMT312: one method, and the last change taken back and written again }
  var OneMethod: string:= 'format-method|--in|{D}\FmtU.pas|--line|9|--no-ini|--apply|--formatter|' + TPath.Combine(pRepo, 'third_party\yadf2\bin64\YADF2.exe');
  Add('format-method', [TPair<string, string>.Create('FmtU.pas', FORMAT_PAS)], [OneMethod]);
  Add('undo-change', [TPair<string, string>.Create('FmtU.pas', FORMAT_PAS)], [OneMethod, 'undo-change|--in|{D}\FmtU.pas', OneMethod]);
  var Classes: TFiles:= [];
  for var F: TPair<string, string> in FolderOf('lint-project\visualrealign\lib', ['System.Classes.pas', 'Vcl.Controls.pas', 'Vcl.Forms.pas', 'Vcl.StdCtrls.pas']) do
    Classes:= Classes + [TPair<string, string>.Create('lib\' + F.Key, F.Value)];
  var Cut: TFiles:= Classes + [TPair<string, string>.Create('app\CutU.pas', CUT_PAS), TPair<string, string>.Create('app\CutU.dfm', CUT_DFM)];
  var Known: TArray<string>:= ['index|{D}\lib|--db|{D}\lib.sqlite|--library-db|none', 'index|{D}\app|--db|{D}\p.sqlite|--library-db|none', REALIGN + '|--apply'];
  Add('form-realign', Cut, Known);
  { taken back, then written again: what --undo gave back is what the second run works on }
  Add('form-realign --undo', Cut, Known + [REALIGN + '|--undo', REALIGN + '|--apply']);
  var White: TFiles:= Classes + [TPair<string, string>.Create('app\WhiteU.pas', WHITE_PAS), TPair<string, string>.Create('app\WhiteU.dfm', WHITE_DFM)];
  { a slice of its own: the cases above keep theirs }
  var Coloured: TArray<string>:= Copy(Known, 0, High(Known)) + [COLOURS + '|--code|--apply'];
  Add('form-colours', White, Coloured);
  { a unit that is newer than the index is not changed }
  Add('form-colours --undo', White, Coloured + [COLOURS + '|--undo', Known[1], COLOURS + '|--code|--apply']);
  var Box: TFiles:= Classes + [TPair<string, string>.Create('app\BoxU.pas', BOX_PAS), TPair<string, string>.Create('app\BoxU.dfm', BOX_DFM)];
  const TakeAway = REMOVE_BOX + '|--form|{D}\app\BoxU.dfm|--name|Frame|--apply|--no-compile-gate';
  var Boxed: TArray<string>:= Copy(Known, 0, High(Known)) + [TakeAway];
  Add('form-remove-container', Box, Boxed);
  Add('form-remove-container --undo', Box, Boxed + [REMOVE_BOX + '|--undo', Known[1], TakeAway]);
  Result:= Cases;
end;

function RemarkCase: TEncCase;
const
  SHA_LEN = 12;
begin
  Result:= Default(TEncCase);
  Result.Name := 'document --describe-in-remarks';
  Result.Files:= [TPair<string, string>.Create('BaseU.pas', BASE_PAS), TPair<string, string>.Create('CallU.pas', CALL_PAS), TPair<string, string>.Create('b\facts.json', FACTS),
    TPair<string, string>.Create('b\description.ai.md', 'AI-written description -- stub-model via local, 2026-12-21, facts ' + Copy(THashSHA2.GetHashString(FACTS).ToLower, 1, SHA_LEN) + ', prompt 1'#13#10#13#10 +
      'BaseU.Target is called by CallU.One. It adds nothing else.'#13#10)];
  Result.Steps:= [INDEX_DB, 'document|--qname|BaseU.Target|--db|{D}\p.sqlite|--describe-in-remarks|{D}\b|--apply|--no-backup'];
end;

procedure WriteAiSettings(const pAppData: string);
begin
  var Folder: string:= TPath.Combine(pAppData, 'drag-lint');
  TDirectory.CreateDirectory(Folder);
  TFile.WriteAllText(TPath.Combine(Folder, 'settings.json'), '{"aiDescribe": {"enabled": true, "model": "stub-model", "endpoint": "http://127.0.0.1:1/v1", "timeoutSec": 20}}', TEncoding.ASCII);
end;

{ the files of a list row: a unit, or the units of a folder (mask) }
function FilesOfRow(const pPath: string): TArray<string>;
begin
  if not pPath.Contains('*') then Exit(TArray<string>.Create(pPath));
  Result:= nil;
  for var F: string in TDirectory.GetFiles(ExtractFilePath(pPath), ExtractFileName(pPath)) do
    if not F.EndsWith('.fixed.pas') then Result:= Result + [F];
end;

{ 1-based number of the line with pPart }
function LineOf(const pText, pPart: string): string;
begin
  var Place: Integer:= pText.IndexOf(pPart);
  Assert(Place >= 0, pPart);
  Result:= IntToStr(Length(pText.Substring(0, Place).Split([#13#10])));
end;

{ the case pFrom of v290encproof under the name of a fix, with pStep in place of its last pDrop steps }
function Derived(const pAll: TArray<TEncCase>; const pFrom, pRule: string; pDrop: Integer; const pSteps: TArray<string>): TEncCase;
begin
  for var C: TEncCase in pAll do
    if C.Name = pFrom then
    begin
      Result:= C;
      Result.Name := 'fix:' + pRule;
      Result.Steps:= Copy(C.Steps, 0, Length(C.Steps) - pDrop) + pSteps;
      Exit;
    end;
  raise EArgumentException.Create('no case ' + pFrom);
end;

{ the fixes that need a unit of their own: a line, a project, a rule set or an older step }
function HandFixCases(const pRepo: string): TArray<TEncCase>;
const
  LINES = #13#10;
  LIMIT_PAS = 'unit LimitU; // ' + ENC_WORD + LINES + LINES + 'interface' + LINES + LINES + 'function Total: Integer; // ' + ENC_WORD + LINES + LINES + 'implementation' + LINES + LINES +
    'function Total: Integer;' + LINES + 'begin' + LINES + '  { ' + ENC_WORD + ' } Result:= 4711; // ' + ENC_WORD + LINES + 'end;' + LINES + LINES + 'end.' + LINES;
  NEST_PAS = 'unit WithU; // ' + ENC_WORD + LINES + LINES + 'interface' + LINES + LINES + 'procedure Go;' + LINES + LINES + 'implementation' + LINES + LINES + 'type' + LINES +
    '  TInner = record' + LINES + '    X: Integer;' + LINES + '  end;' + LINES + '  TOuter = record' + LINES + '    S: string;' + LINES + '    I: TInner;' + LINES + '  end;' + LINES + LINES +
    'procedure Go;' + LINES + 'var' + LINES + '  P: TOuter;' + LINES + 'begin' + LINES + '  with P do' + LINES + '  begin' + LINES + '    S:= ''' + ENC_WORD + '''; // ' + ENC_WORD + LINES +
    '    with I do' + LINES + '      X:= 1; // ' + ENC_WORD + LINES + '  end;' + LINES + 'end;' + LINES + LINES + 'end.' + LINES;
  CAST_PAS = 'unit WithU; // ' + ENC_WORD + LINES + LINES + 'interface' + LINES + LINES + 'type' + LINES + '  TThing = class' + LINES + '    procedure Go(const pText: string);' + LINES + '  end;' + LINES + LINES +
    'procedure Go;' + LINES + LINES + 'implementation' + LINES + LINES + 'procedure TThing.Go(const pText: string);' + LINES + 'begin' + LINES + 'end;' + LINES + LINES +
    'procedure Go;' + LINES + 'var' + LINES + '  Thing: TThing;' + LINES + 'begin' + LINES + '  Thing:= nil;' + LINES + '  { ' + ENC_WORD + ' } TThing(Thing).Go(''' + ENC_WORD + '''); // ' + ENC_WORD + LINES + 'end;' + LINES + LINES + 'end.' + LINES;
  { a variable outside with the name of a field: the with hides it }
  HIDE_PAS = 'unit WithU; // ' + ENC_WORD + LINES + LINES + 'interface' + LINES + LINES + 'procedure Go;' + LINES + LINES + 'implementation' + LINES + LINES + 'type' + LINES +
    '  TPart = record' + LINES + '    S: string;' + LINES + '  end;' + LINES + LINES + 'var' + LINES + '  S: string; // ' + ENC_WORD + LINES + LINES + 'procedure Go;' + LINES + 'var' + LINES + '  P: TPart;' + LINES +
    'begin' + LINES + '  S:= ''' + ENC_WORD + ''';' + LINES + '  with P do' + LINES + '    S:= ''' + ENC_WORD + '''; // ' + ENC_WORD + LINES + 'end;' + LINES + LINES + 'end.' + LINES;
  SITE_PAS = 'unit uCsLog; // ' + ENC_WORD + LINES + LINES + 'interface' + LINES + LINES + 'type' + LINES + '  TCsLogger = class' + LINES + '  public' + LINES + '    procedure Send(const S: string);' + LINES + '  end;' + LINES + LINES +
    'var' + LINES + '  CsSite: TCsLogger;' + LINES + LINES + 'implementation' + LINES + LINES + 'procedure TCsLogger.Send(const S: string);' + LINES + 'begin' + LINES + 'end;' + LINES + LINES + 'end.' + LINES;
  NEEDS_PAS = 'unit uImplUse; // ' + ENC_WORD + LINES + LINES + 'interface' + LINES + LINES + 'procedure DoIt; // ' + ENC_WORD + LINES + LINES + 'implementation' + LINES + LINES + 'procedure DoIt;' + LINES + 'begin' + LINES +
    '  CsSite.Send(''' + ENC_WORD + '''); // ' + ENC_WORD + LINES + 'end;' + LINES + LINES + 'end.' + LINES;
  STUB_PAS = 'unit System;' + LINES + 'interface' + LINES + 'implementation' + LINES + 'end.' + LINES;
  FIX = 'lint|--in|{D}\%0:s|--fix|--fix-rule|%1:s|--enable|%1:s|--apply|--no-backup';
  DB = '|--db|{D}\p.sqlite';
  PROJECT = '|--project|{D}\Demo.dproj|--library-db|none' + DB;
  INDEX = 'index|{D}' + DB + '|--library-db|none';
  UNGATED = '|--no-compile-gate';
  LINE = '|--fix-line|';
begin
  var All: TArray<TEncCase>:= EncVerbCases(pRepo);

  { a unit in the place of WithU in the project of 'unwith, literals' }
  var InProject: TFunc<string, string, string, TEncCase>:=
    function(pRule, pText, pMark: string): TEncCase
    begin
      Result:= Derived(All, 'unwith, literals', pRule, 1, []);
      Result.Files:= Copy(Result.Files);
      Result.Files[0].Value:= pText;
      Result.Steps:= [INDEX, Format(FIX, ['WithU.pas', pRule]) + PROJECT + LINE + LineOf(pText, pMark)];
    end;

  var Limit: TEncCase:= Default(TEncCase);
  Limit.Name := 'fix:extract-constant';
  Limit.Files:= [TPair<string, string>.Create('LimitU.pas', LIMIT_PAS)];
  Limit.Steps:= [Format(FIX, ['LimitU.pas', 'extract-constant']) + UNGATED + '|--name|ORDER_LIMIT' + LINE + LineOf(LIMIT_PAS, '4711')];
  var Order: TEncCase:= Default(TEncCase);
  Order.Name := 'fix:uses-not-alphabetical';
  Order.Files:= [TPair<string, string>.Create('before.pas', Loaded(TPath.Combine(pRepo, 'tests\fixtures\v167\autofix\uses-not-alphabetical\before.pas'))),
                 TPair<string, string>.Create('drag-lint-lint.json', Loaded(TPath.Combine(pRepo, 'tests\fixtures\v167\autofix\strict\drag-lint-lint.json')))];
  Order.Steps:= [Format(FIX, ['before.pas', 'uses-not-alphabetical']) + UNGATED + '|--config|{D}\drag-lint-lint.json'];
  var Needs: TEncCase:= Default(TEncCase);
  Needs.Name := 'fix:unit-missing-from-uses';
  Needs.Files:= [TPair<string, string>.Create('uImplUse.pas', NEEDS_PAS), TPair<string, string>.Create('uCsLog.pas', SITE_PAS), TPair<string, string>.Create('System.pas', STUB_PAS)];
  Needs.Steps:= [INDEX, Format(FIX, ['uImplUse.pas', 'unit-missing-from-uses']) + '|--rule|unit-missing-from-uses' + UNGATED + DB];
  var Refresh: TEncCase:= Default(TEncCase);
  Refresh.Name := 'fix:doc-engine-refresh';
  Refresh.Files:= [TPair<string, string>.Create('BaseU.pas', BASE_PAS), TPair<string, string>.Create('CallU.pas', CALL_PAS)];
  { documented with one caller, then a second one is written }
  Refresh.Steps:= [INDEX_DB, 'document|--unit|{D}\BaseU.pas|--apply|--no-backup' + DB, '!edit|CallU.pas|  Idle;|  Target;', INDEX_DB,
    Format(FIX, ['BaseU.pas', 'doc-engine-refresh']) + '|--library-db|none|--project-rules' + UNGATED + DB];
  var Raised: TEncCase:= Derived(All, 'exceptions-sync', 'raise-bare-exception', 0, [INDEX]);
  Raised.Steps:= Raised.Steps + [Format(FIX, ['Raiser.pas', 'raise-bare-exception']) + UNGATED + '|--library-db|none|--config|{D}\drag-lint-lint.json' + DB + LINE + LineOf(Raised.Files[0].Value, 'raise Exception')];
  var Plain: TEncCase:= Derived(All, 'unwith, literals', 'with-statement', 1, []);
  Result:= [Limit, Order, Needs, Refresh, Raised, InProject('with-statement', Plain.Files[0].Value, 'with P do'), InProject('nested-with', NEST_PAS, 'with I do'),
    InProject('with-hides-outer-symbol', HIDE_PAS, 'with P do'), InProject('redundant-cast', CAST_PAS, 'TThing(Thing)')];
end;
function MoreFixCases(const pRepo: string): TArray<TEncCase>;
const
  LIST = 'tests\fixtures\v300\writers\fixes.tsv';
  WRITE = '|--fix|--fix-rule|%0:s|--enable|%0:s|--apply|--no-backup|--no-compile-gate';
  LIBRARY_SOURCE = 'tests\lint-claims\b\library'; { a stand-in with TObject }
  LIBRARY_DB = '{D}\lib.sqlite';
begin
  Result:= HandFixCases(pRepo);
  for var Line: string in TFile.ReadAllLines(TPath.Combine(pRepo, LIST)) do
  begin
    { rule, unit or mask, file = lint of the unit / index = lint-all with an index / library = with a library index too }
    var Cells: TArray<string>:= Line.Split([#9]);
    if Line.StartsWith('#') or (Length(Cells) < 3) then Continue; // dl:ok magic-literal@1478 -- three columns, named above
    var C: TEncCase:= Default(TEncCase);
    C.Name:= 'fix:' + Cells[0];
    for var Path: string in FilesOfRow(TPath.Combine(pRepo, Cells[1].Replace('/', '\'))) do
    begin
      C.Files:= C.Files + [TPair<string, string>.Create(ExtractFileName(Path), Loaded(Path))];
      var Form: string:= ChangeFileExt(Path, '.dfm');
      if not SameText(ExtractFileExt(Path), '.dfm') and TFile.Exists(Form) then C.Files:= C.Files + [TPair<string, string>.Create(ExtractFileName(Form), Loaded(Form))];
    end;
    var Lib: string:= (if Cells[2] = 'library' then LIBRARY_DB else 'none');
    var Db: string:= '|--db|{D}\p.sqlite|--library-db|' + Lib;
    if Cells[2] = 'file' then C.Steps:= ['lint|--file|{D}\' + C.Files[0].Key + Format(WRITE, [Cells[0]])]
    else C.Steps:= ['index|{D}' + Db, 'lint-all' + Db + Format(WRITE, [Cells[0]])];
    if Cells[2] = 'library' then C.Steps:= ['index|' + TPath.Combine(pRepo, LIBRARY_SOURCE) + '|--db|' + LIBRARY_DB + '|--library-db|none'] + C.Steps;
    Result:= Result + [C];
  end;
end;

end.

unit DLT.V290encproof.Cases;

/// <summary>2.9 ENCPROOF29: the writing commands and their fixtures.</summary>

interface

uses
  DLT.V290encproof.Core;

/// <summary>Every writing verb but the lint fixes.</summary>
/// <param name="pRepo">Root of the repository: the fixtures of the refactoring tests are used.</param>
/// <returns>The cases.</returns>
function EncVerbCases(const pRepo: string): TArray<TEncCase>;

/// <summary>One case for each fixture of the lint fixes (tests\autofix\fixtures).</summary>
/// <param name="pRepo">Root of the repository.</param>
/// <returns>The cases, named `fix:rule/fixture`.</returns>
function EncFixCases(const pRepo: string): TArray<TEncCase>;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections;

const
  INDEX_STEP = 'index|{D}|--db|{D}\p.sqlite|--library-db|none';
  DB_ARG = '|--db|{D}\p.sqlite';
  WRITE = '|--apply|--no-backup';
  UNGATED = '|--no-compile-gate';

  { ~ = line end }
  DEMO_PAS = 'unit DemoU;~~interface~~uses~  System.SysUtils, System.Classes;~~type~  TColorKind = (ckRed, ckBlue);~~' +
    '  TShape = class~  private~    FName: string;~    procedure Dead;~  public~    function Sum(pA, pB: Integer): Integer;~' +
    '    function Label2(pKind: Integer): string;~    property Name: string read FName write FName;~  end;~~function UseSum(pShape: TShape): string;~~implementation~~' +
    'procedure TShape.Dead;~begin~  FName:= ''dead text'';~end;~~function TShape.Sum(pA, pB: Integer): Integer;~begin~  Result:= pA + pB;~end;~~' +
    'function TShape.Label2(pKind: Integer): string;~begin~  Result:= ''label text'' + IntToStr(pKind);~end;~~' +
    'function UseSum(pShape: TShape): string;~var~  Count: Integer;~  Text: string;~begin~  Count:= pShape.Sum(1, 2);~  Text:= ''the sum is '' + IntToStr(Count);~' +
    '  if Count > 5 then Text:= ''big one '' + IntToStr(pShape.Sum(3, 4)) + Text;~  Result:= Text + pShape.Label2(Count);~end;~~end.~';
  USE_PAS = 'unit DemoUse;~~interface~~uses~  DemoU;~~procedure Go;~~implementation~~uses~  System.SysUtils;~~procedure Go;~begin~  var Shape:= TShape.Create;~  try~' +
    '    Writeln(''first text '', Shape.Sum(1, 2), '' second text'');~    Shape.Name:= ''name text'' + IntToStr(Shape.Sum(4, 5));~  finally~    Shape.Free;~  end;~end;~~end.~';
  DEMO_DPR = 'program Demo;~~{$APPTYPE CONSOLE}~~uses~  DemoU in ''DemoU.pas'',~  DemoUse in ''DemoUse.pas'';~~begin~  Go;~end.~';
  DEMO_DPROJ = '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">~  <PropertyGroup>~    <MainSource>Demo.dpr</MainSource>~' +
    '    <DCC_Namespace>System;Winapi;Vcl;$(DCC_Namespace)</DCC_Namespace>~  </PropertyGroup>~  <ItemGroup>~    <DelphiCompile Include="$(MainSource)"><MainSource>MainSource</MainSource></DelphiCompile>~' +
    '    <DCCReference Include="DemoU.pas"/>~    <DCCReference Include="DemoUse.pas"/>~  </ItemGroup>~' +
    '  <Import Project="$(BDS)\Bin\CodeGear.Delphi.Targets"/>~</Project>~';
  OTHER_PAS = 'unit OtherU;~~interface~~type~  TOther = class~  end;~~implementation~~end.~';
  FAR_PAS = 'unit FarU;~~interface~~uses~  System.SysUtils;~~implementation~~procedure Go;~begin~  var X: TObject:= TOther.Create;~  X.Free;~end;~~end.~';
  TAGGED_PAS = 'unit TagU;~~interface~~/// <summary>Sum text</summary>~/// <remarks>~/// words by hand~/// <!-- drag-lint:auto BEGIN -->~' +
    '/// <para>Called from: [ProjA]uA.A1 (uA.pas), uA.A2 (uA.pas), [ProjB]uB.B1 (uB.pas)</para>~/// <!-- drag-lint:auto END -->~/// </remarks>~' +
    'procedure SharedProc;~~implementation~~procedure SharedProc;~begin~  Writeln(''shared text'');~end;~~end.~';
  MARK_PAS = 'unit MarkU;~~interface~~procedure Go;~~implementation~~procedure Go;~begin~  Writeln(''one text'');   // dl:bk3~  // dl:bk:A7K3QX -- check the lock order~' +
    '  Writeln(''two text'');  // dl:bk4 words~end;~~end.~';
  RAISER_PAS = 'unit Raiser;~~interface~~procedure Go;~~implementation~~uses~  System.SysUtils;~~procedure Go;~begin~  raise Exception.Create(''Order total is negative''); // ''''''''~end;~~end.~';
  EXC_PAS = 'unit uExceptionDefinitions;~~interface~~uses~  System.SysUtils;~~implementation~~end.~';
  FORM_PAS = 'unit MainF;~~interface~~uses~  System.Classes, Vcl.Forms, Vcl.StdCtrls;~~type~  TMainForm = class(TForm)~    Button1: TButton;~    procedure Button1Click(Sender: TObject);~' +
    '  end;~~implementation~~{$R *.dfm}~~procedure TMainForm.Button1Click(Sender: TObject);~begin~  Button1.Font.Name:= ''Arial''; Button1.Caption:= ''clicked text'';~end;~~end.~';
  FORM_DFM = 'object MainForm: TMainForm~  Caption = ''Main text''~  Font.Name = ''Arial''~  object Button1: TButton~    Caption = ''Press text''~    Hint = ''hint text''~' +
    '    Font.Name = ''Arial''~    OnClick = Button1Click~  end~end~';
  NEED_PAS = 'unit NeedU;~~interface~~uses~  System.SysUtils,~  OtherU;~~procedure Go;~~implementation~~procedure Go;~begin~  var X: TOther:= TOther.Create;~  Writeln(''need text'', X.ClassName);~  X.Free;~end;~~end.~';
  { line 8 = the parameters }
  { repo sync-events: a handler with text goes from the form Src to the form Dst }
  EVENT_FIELD = '~  object Query1: TFDQuery~    SQL.Strings = (~      ''SELECT ID, QTY FROM DEMO_ORDER'')~    object Query1QTY: TIntegerField~      FieldName = ''QTY''~';
  EVENT_FIELD_END = '    end~  end~end~';
  EVENT_USES = '~~interface~~uses~  System.SysUtils, System.Classes, Data.DB, FireDAC.Comp.Client, Vcl.Forms;~~type~';
  EVENT_VARS = '    Query1: TFDQuery;~    Query1QTY: TIntegerField;~';
  EVENT_SRC_PAS = 'unit SrcForm;' + EVENT_USES + '  TSrcForm = class(TForm)~' + EVENT_VARS + '    procedure Query1QTYValidate(Sender: TField);~  end;~~implementation~~{$R *.dfm}~~' +
    'procedure TSrcForm.Query1QTYValidate(Sender: TField);~begin~  if Query1QTY.AsInteger < 0 then~    raise Exception.Create(''negative '');~end;~~end.~';
  EVENT_DST_PAS = 'unit DstForm;' + EVENT_USES + '  TDstForm = class(TForm)~' + EVENT_VARS + '  end;~~implementation~~{$R *.dfm}~~end.~';
  TRAP_PAS = 'unit TrapU;~~interface~~function Fun1(pA: Integer): Integer;~function Fun2(pA: Integer): Integer;~function Trap(const Ab, Cd, Ef: string; pX: TObject): Boolean;~procedure Go(Parm1234, Parm5678: Integer);~~implementation~~uses~  System.SysUtils;~~' +
    'function Fun1(pA: Integer): Integer;~begin~  Result:= pA;~end;~~function Fun2(pA: Integer): Integer;~begin~  Result:= pA + 1;~end;~~' +
    'function Trap(const Ab, Cd, Ef: string; pX: TObject): Boolean;~var~  {w} Used1234, Dead1234, Kept1234, Gone1234: Integer;~begin~  {w} Used1234:= Fun1(1) + Fun2(1) + Fun1(2) + Fun2(2) + Fun1(3); Kept1234:= Used1234;~' +
    '  {w} Result:= (UpperCase(Ab) = UpperCase(Cd)) or (UpperCase(Ab) = UpperCase(Ef));~  {w} if (Length(Ab) = 0) or (Length(Cd) = 0) or (Length(Ef) = 0) then Result:= Kept1234 = $aB + $aC + $aD;~' +
    '  {w} if (pX = nil) or (pX <> nil) or (Result = True) or (Result = True) then Result:= (((Kept1234 > 1)));~end;~~' +
    'procedure Go(Parm1234, Parm5678: Integer);~begin~  {w} if (Parm1234 = Parm5678) or (Parm5678 = Parm1234) then Writeln(''go '', Parm1234, Parm5678);~end;~~end.~';
  WITH_PAS = 'unit WithU;~~interface~~type~  TPair2 = record~    X: Integer;~    S: string;~  end;~~procedure Go;~~implementation~~procedure Go;~var~  P: TPair2;~begin~  with P do~  begin~' +
    '    S:= ''with text'';~    X:= Length(S);~    Writeln(''inner '', S, '' and '', X);~  end;~end;~~end.~';
  LIB_BASE = 'unit LibBase;~~interface~~uses~  Classes;~~type~  TPicBase = class(TComponent)~  end;~  TSrcPic = class(TPersistent)~  end;~~implementation~~end.~';
  LIB_OLD = 'unit LibOld;~~interface~~uses~  Classes, LibBase;~~type~  TPicOld = class(TPicBase)~  private~    FCaption: string;~  published~    property Caption: string read FCaption write FCaption;~  end;~~implementation~~end.~';
  LIB_NEW = 'unit LibNew;~~interface~~uses~  Classes, LibBase;~~type~  TPicNew = class(TPicBase)~  private~    FTitle: string;~  published~    property Title: string read FTitle write FTitle;~  end;~~implementation~~end.~';
  CONV_PAS = 'unit ConvF;~~interface~~uses~  Classes, LibBase, LibOld;~~type~  TConvForm = class(TComponent)~    pic1: TPicOld;~    procedure Go;~  end;~~implementation~~{$R *.dfm}~~' +
    'procedure TConvForm.Go;~begin~  pic1.Caption:= ''caption text'';~end;~~end.~';
  CONV_DFM = 'object ConvForm: TConvForm~  object pic1: TPicOld~    Caption = ''pic text''~  end~end~';
  CONV_RULES = '#convert TPicOld -> TPicNew~#link Title <- Caption~#use LibNew~#unuse LibOld~';
  CYC_A = 'unit CycA;~~interface~~uses~  CycB;~~procedure DoA;~~implementation~~procedure DoA;~begin~  Writeln(''a text'');~  if False then DoB(nil);~end;~~end.~';
  CYC_B = 'unit CycB;~~interface~~procedure DoB(pX: TObject);~~implementation~~uses~  CycA;~~procedure DoB(pX: TObject);~begin~  if False then DoA;~end;~~end.~';

{ ~ is a line end }
function Lines(const pText: string): string;
begin
  Result:= pText.Replace('~', #13#10);
end;

type
  TFiles = TArray<TPair<string, string>>;

function FilesOf(const pPairs: array of string): TFiles;
begin
  Result:= nil;
  for var I: Integer:= 0 to High(pPairs) div 2 do
    Result:= Result + [TPair<string, string>.Create(pPairs[I * 2], Lines(pPairs[I * 2 + 1]))];
end;

function Loaded(const pPath: string): string;
begin
  Result:= TEncoding.ANSI.GetString(TFile.ReadAllBytes(pPath)).Replace(#13#10, #10).Replace(#10, #13#10);
end;

function FolderFiles(const pRepo, pFolder: string): TFiles;
begin
  Result:= nil;
  for var F: string in TDirectory.GetFiles(TPath.Combine(pRepo, 'tests\fixtures\' + pFolder)) do
    if MatchText(ExtractFileExt(F), ['.pas', '.dpr', '.dproj', '.inc', '.dfm', '.binsrc']) then
      Result:= Result + [TPair<string, string>.Create(ExtractFileName(F).Replace('.binsrc', '.dfm'), Loaded(F))];
end;

function NewCase(const pName: string; const pFiles: TFiles; const pSteps: TArray<string>; const pAscii: string = ''): TEncCase; // dl:ok default-parameter -- one case of thirty needs it
begin
  Result.Name     := pName;
  Result.Files    := pFiles;
  Result.Steps    := pSteps;
  Result.AsciiFile:= pAscii;
end;

// {N:text} in a step = number of the first line with text in the file the step names, else in the first file
function WithLineNumbers(const pCase: TEncCase): TEncCase;
begin
  Result:= pCase;
  Result.Steps:= Copy(pCase.Steps);
  for var I: Integer:= 0 to High(Result.Steps) do
  begin
    var Text: string:= pCase.Files[0].Value;
    for var F: TPair<string, string> in pCase.Files do
      if Result.Steps[I].Contains('\' + F.Key + '|') then Text:= F.Value;
    var M: TMatch:= TRegEx.Match(Result.Steps[I], '\{N:([^}]*)\}');  // dl:ok regex-created-in-loop@315f -- a short list, read once
    while M.Success do
    begin
      var Place: Integer:= Text.IndexOf(M.Groups[1].Value);
      Assert(Place >= 0, pCase.Name + ': ' + M.Value);
      Result.Steps[I]:= Result.Steps[I].Replace(M.Value, IntToStr(Length(Text.Substring(0, Place).Split([#13#10]))));
      M:= M.NextMatch;
    end;
  end;
end;

{ pHeader = a routine header: group 1 its kind, group 2 its parameters }
function RoutineDoc(const pHeader: TMatch; const pIndent: string): string;
begin
  Result:= pIndent + '/// <summary>Old ' + ENC_WORD + ' text</summary>'#13#10;
  if pHeader.Groups.Count > 2 then
    for var P: string in pHeader.Groups[2].Value.Split([';']) do
      for var Name: string in TRegEx.Replace(P.Split([':'])[0], '^\s*(const|var|out)\s+', '').Split([',']) do  // dl:ok regex-created-in-loop@b73b -- a short list, read once
        if Name.Trim <> '' then Result:= Result + pIndent + '/// <param name="' + Name.Trim + '">The ' + ENC_WORD + ' value</param>'#13#10;
  if pHeader.Groups[1].Value = 'function' then Result:= Result + pIndent + '/// <returns>A ' + ENC_WORD + ' result</returns>'#13#10;
  Result:= Result + pIndent + '/// <remarks>Since ' + ENC_WORD + '</remarks>'#13#10;
end;

{ Text that stands in the file already and is read, moved or merged by the commands: doc comments of every kind above the
  declarations, plain comments above members and bodies, a comment as first line of each body }
function RichPascal(const pText: string): string;
begin
  Result:= '';
  var InInterface: Boolean:= True;
  var Before: string:= '';
  for var Line: string in pText.Split([#13#10]) do
  begin
    var Indent: string:= Line.Substring(0, Line.Length - Line.TrimLeft.Length);
    var M: TMatch:= TRegEx.Match(Line, '^\s*(?:class )?(procedure|function|constructor|destructor) [\w.]+(?:\((.*?)\))?');  // dl:ok regex-created-in-loop@ffa2 -- a short list, read once
    var New: string:= '';
    if Line = 'implementation' then InInterface:= False;
    if InInterface and not Before.TrimLeft.StartsWith('//') then
    begin
      if M.Success then New:= RoutineDoc(M, Indent)
      else if TRegEx.IsMatch(Line, '^\s+\w+ = (class|record|\()') then New:= Indent + '/// <summary>Type ' + ENC_WORD + ' text</summary>'#13#10  // dl:ok regex-created-in-loop@53e0 -- a short list, read once
      else if Line.TrimLeft.StartsWith('property ') then New:= Indent + '// Loose ' + ENC_WORD + ' words'#13#10;
    end
    else if not InInterface and M.Success and (Indent = '') then New:= '{ Block ' + ENC_WORD + ' words }'#13#10'// Line ' + ENC_WORD + ' words'#13#10;
    Result:= Result + New + Line + #13#10;  // dl:ok concat-in-loop@48f1 -- small fixtures
    if (Line = 'begin') and (Before <> '') then Result:= Result + '  // Moved ' + ENC_WORD + ' words'#13#10;
    Before:= Line;
  end;
  Result:= Result.Substring(0, Result.Length - Length(#13#10));
end;

function RichCase(const pCase: TEncCase): TEncCase;
begin
  Result:= pCase;
  Result.Name := 'rich: ' + pCase.Name;
  Result.Files:= nil;
  for var F: TPair<string, string> in pCase.Files do
    Result.Files:= Result.Files + [TPair<string, string>.Create(F.Key, if F.Key.EndsWith('.pas') then
      RichPascal(F.Value.Replace('Sum text', 'Sum ' + ENC_WORD + ' text').Replace('words by hand', 'words ' + ENC_WORD + ' by hand')) else F.Value)];
end;

{ pNames = a pattern of whole words: they get the word at their end, in the files, the file names and the commands }
function RenamedCase(const pCase: TEncCase; const pTitle, pNames: string): TEncCase;
begin
  Result:= pCase;
  Result.Name := pTitle + pCase.Name;
  Result.Files:= nil;
  var Names: TRegEx:= TRegEx.Create('\b(' + pNames + ')\b');
  for var F: TPair<string, string> in pCase.Files do
    Result.Files:= Result.Files + [TPair<string, string>.Create(Names.Replace(F.Key, '$1' + ENC_WORD), Names.Replace(F.Value, '$1' + ENC_WORD))];
  Result.Steps:= nil;
  for var S: string in pCase.Steps do Result.Steps:= Result.Steps + [Names.Replace(S, '$1{W}')];
end;

function EncVerbCases(const pRepo: string): TArray<TEncCase>;
var
  Cases: TArray<TEncCase>;

  { a verb that needs the index }
  procedure Add(const pName: string; const pFiles: TFiles; const pCommand: string; const pAscii: string = ''); // dl:ok default-parameter -- as NewCase
  begin
    Cases:= Cases + [NewCase(pName, pFiles, [INDEX_STEP, pCommand.Replace('/', '|') + DB_ARG], pAscii)];
  end;

begin
  Cases:= nil;
  var Demo: TFiles:= FilesOf(['DemoU.pas', DEMO_PAS, 'DemoUse.pas', USE_PAS, 'Demo.dpr', DEMO_DPR, 'Demo.dproj', DEMO_DPROJ]);
  var Prev: TFiles:= FolderFiles(pRepo, 'refactor\refprev');
  var Conv: TFiles:= FilesOf(['LibBase.pas', LIB_BASE, 'LibOld.pas', LIB_OLD, 'LibNew.pas', LIB_NEW, 'ConvF.pas', CONV_PAS, 'ConvF.dfm', CONV_DFM, 'c.rules', CONV_RULES]);
  var Form: TFiles:= FilesOf(['MainF.pas', FORM_PAS, 'MainF.dfm', FORM_DFM]);

  Add('document --qname', Demo, 'document/--qname/DemoU.TShape.Sum/--stubs' + WRITE);
  Add('document --unit', Demo, 'document/--unit/{D}\DemoU.pas/--stubs' + WRITE);
  Add('document --project', Demo, 'document/--project/{D}\Demo.dproj/--stubs' + WRITE);
  Add('document-all', Demo, 'document-all' + WRITE);
  Cases:= Cases + [NewCase('document --strip', Demo, [INDEX_STEP, 'document|--unit|{D}\DemoU.pas|--stubs' + WRITE + DB_ARG, INDEX_STEP,
    'document|--unit|{D}\DemoU.pas|--strip' + WRITE + DB_ARG])];
  Cases:= Cases + [NewCase('document --only-stale', FilesOf(['TagU.pas', TAGGED_PAS]), [INDEX_STEP, 'document|--unit|{D}\TagU.pas|--only-stale' + WRITE + DB_ARG])];
  Cases:= Cases + [NewCase('doc-forget --project', FilesOf(['TagU.pas', TAGGED_PAS]), ['doc-forget|--scope|{D}|--project|ProjA' + WRITE])];
  Cases:= Cases + [NewCase('doc-forget --rename', FilesOf(['TagU.pas', TAGGED_PAS]), ['doc-forget|--scope|{D}|--rename|ProjB=Bee' + WRITE])];
  Cases:= Cases + [NewCase('doc-forget --untagged', FilesOf(['TagU.pas', TAGGED_PAS]), ['doc-forget|--scope|{D}|--untagged' + WRITE])];

  Add('rename symbol', Demo, 'rename/--kind/symbol/--name/DemoU.TShape.Sum/--to/Total/--library-db/none' + WRITE);
  Add('rename symbol to a word outside ASCII', Demo, 'rename/--kind/symbol/--name/DemoU.TShape.Sum/--to/{W}/--library-db/none' + WRITE);
  Add('rename --qname', Demo, 'rename/--qname/DemoU.TShape.Sum/--to/Total/--library-db/none/--no-backup');
  Add('rename event handler', Form, 'rename/--kind/symbol/--name/MainF.TMainForm.Button1Click/--to/PressClick/--library-db/none' + WRITE);
  Add('rename unit', Demo, 'rename/--kind/unit/--name/DemoU/--to/PlainU/--project/{D}\Demo.dproj/--library-db/none/--apply');
  Add('rename unit to a word outside ASCII', Demo, 'rename/--kind/unit/--name/DemoU/--to/{W}/--project/{D}\Demo.dproj/--library-db/none/--apply');
  Add('rename param', Demo, 'rename/--kind/param/--in/{D}\DemoU.pas/--line/{N:function TShape.Sum(}/--col/{C21}/--to/pLeft' + WRITE);
  Add('rename local', Demo, 'rename/--kind/param/--in/{D}\DemoU.pas/--line/{N:  Count: Integer;}/--col/{C3}/--to/Number' + WRITE);

  Add('extract-method', Prev, 'extract-method/--in/{D}\RpUnit.pas/--from-line/{N:Total:= Total + 1;}/--to-line/{N:Total:= Total + 2;}/--name/RpAdd' + UNGATED + WRITE);
  Add('extract-method, literals', Demo, 'extract-method/--in/{D}\DemoU.pas/--from-line/{N:FName:= ''dead text}/--to-line/{N:FName:= ''dead text}/--name/Describe' + UNGATED + WRITE);
  Add('create-enum-helper', Demo, 'create-enum-helper/--qname/DemoU.TColorKind' + UNGATED + WRITE);
  Add('safe-delete', Demo, 'safe-delete/--name/DemoU.TShape.Dead' + UNGATED + WRITE);
  Add('change-signature --add', Demo, 'change-signature/--name/DemoU.TShape.Sum/--add/pC: Integer=0/--library-db/none' + UNGATED + WRITE);
  Add('change-signature --add, text default', Demo, 'change-signature/--name/DemoU.TShape.Sum/--add/pC: string=''{W}''/--library-db/none' + UNGATED + WRITE);
  Add('change-signature --order', Demo, 'change-signature/--name/DemoU.TShape.Sum/--order/pB,pA/--library-db/none' + UNGATED + WRITE);
  Add('create-overload', Demo, 'create-overload/--name/DemoU.TShape.Sum/--signature/pA: Integer/--body-args/pA,1/--library-db/none' + UNGATED + WRITE);
  Add('extract-interface', Demo, 'extract-interface/--class/TShape/--name/IShape/--members/Sum,Label2/--reparent-interfaced/--library-db/none/--project/{D}\Demo.dproj' + WRITE);
  Add('extract-interface --own-unit', Demo, 'extract-interface/--class/TShape/--name/IShape/--members/Sum,Label2/--own-unit/ShapeIntf/--reparent-interfaced/--library-db/none/--project/{D}\Demo.dproj' + WRITE);
  Add('extract-superclass', Demo, 'extract-superclass/--class/DemoU.TShape/--name/TShapeBase/--members/Label2' + UNGATED + WRITE);
  Add('extract-superclass --base-unit', Demo, 'extract-superclass/--class/DemoU.TShape/--name/TShapeBase/--members/Label2/--base-unit/ShapeBase/--project/{D}\Demo.dproj' + UNGATED + WRITE);
  Add('move-member', FolderFiles(pRepo, 'refactor\mvverb'), 'move-member/--name/MvLib.Twice/--to-unit/MvTarget/--library-db/none' + UNGATED + WRITE);
  Add('move-member into an ASCII unit', FolderFiles(pRepo, 'refactor\mvverb'), 'move-member/--name/MvLib.Twice/--to-unit/MvTarget/--library-db/none' + UNGATED + WRITE, 'MvTarget.pas');
  Add('move-member --to-class', FolderFiles(pRepo, 'refactor\mvclass'), 'move-member/--name/CmLib.TCmFoo.AddUp/--to-class/TCmBase/--library-db/none' + UNGATED + WRITE);
  Add('unwith', Prev, 'unwith/--in/{D}\RpUnit.pas/--project/{D}\RpProj.dproj/--library-db/none' + WRITE);
  Add('unwith, literals', FilesOf(['WithU.pas', WITH_PAS, 'OtherU.pas', OTHER_PAS, 'Demo.dpr', DEMO_DPR.Replace('DemoUse', 'WithU').Replace('DemoU', 'OtherU'),
    'Demo.dproj', DEMO_DPROJ.Replace('DemoUse', 'WithU').Replace('DemoU', 'OtherU')]), 'unwith/--in/{D}\WithU.pas/--project/{D}\Demo.dproj/--library-db/none' + WRITE);
  Add('lazy-init', FolderFiles(pRepo, 'refactor\lazyinit'), 'lazy-init/--unit/LiHeavy/--project/{D}\LiProj.dproj/--library-db/none' + WRITE);
  Add('narrow-param', FolderFiles(pRepo, 'refactor\narrowparam'), 'narrow-param/--routine/NpUse.THost.ViaRoot/--project/{D}\NarrowParam.dproj/--library-db/none' + WRITE);
  Add('find-unit', FilesOf(['OtherU.pas', OTHER_PAS, 'FarU.pas', FAR_PAS]), 'find-unit/--name/TOther/--in/{D}\FarU.pas' + UNGATED + WRITE);
  Add('uses-fix', FilesOf(['OtherU.pas', OTHER_PAS, 'NeedU.pas', NEED_PAS, 'Demo.dpr', DEMO_DPR.Replace('DemoUse', 'NeedU').Replace('DemoU', 'OtherU'),
    'Demo.dproj', DEMO_DPROJ.Replace('DemoUse', 'NeedU').Replace('DemoU', 'OtherU')]), 'uses-fix/{D}\NeedU.pas/--project/{D}\Demo.dproj/--platform/win64/--library-db/none/--remove-unused/--apply');
  Add('cycles --fix', FilesOf(['CycA.pas', CYC_A, 'CycB.pas', CYC_B, 'Demo.dpr', DEMO_DPR.Replace('DemoUse', 'CycB').Replace('DemoU', 'CycA').Replace('Go;', 'DoA;'),
    'Demo.dproj', DEMO_DPROJ.Replace('DemoUse', 'CycB').Replace('DemoU', 'CycA')]), 'cycles/--fix/--project/{D}\Demo.dproj/--library-db/none/--no-reindex' + WRITE);

  Cases:= Cases + [NewCase('shared-unit', FilesOf(['OtherU.pas', OTHER_PAS]), ['shared-unit|--in|{D}\OtherU.pas|--add-project|Billing|--apply'])];
  Cases:= Cases + [NewCase('allow', FilesOf(['Raiser.pas', RAISER_PAS]), ['allow|{D}\Raiser.pas|--fix-line|{N:raise Exception}|--fix-rule|raise-bare-exception|--enable|raise-bare-exception|--reason|kept for old clients|--apply'])];
  Cases:= Cases + [NewCase('allow, reason outside ASCII', FilesOf(['Raiser.pas', RAISER_PAS]), ['allow|{D}\Raiser.pas|--fix-line|{N:raise Exception}|--fix-rule|raise-bare-exception|--enable|raise-bare-exception|--reason|kept for {W}|--apply'])];
  Cases:= Cases + [NewCase('bookmarks-strip', FilesOf(['MarkU.pas', MARK_PAS]), ['bookmarks-strip|--in|{D}\MarkU.pas|--output|{D}\bk.json|--apply'])];
  Cases:= Cases + [NewCase('bookmarks-restore', FilesOf(['MarkU.pas', MARK_PAS]), ['bookmarks-strip|--in|{D}\MarkU.pas|--output|{D}\bk.json|--apply', 'bookmarks-restore|--from|{D}\bk.json|--apply'])];
  Cases:= Cases + [NewCase('exceptions-sync', FilesOf(['Raiser.pas', RAISER_PAS, 'uExceptionDefinitions.pas', EXC_PAS, 'drag-lint-lint.json', '{"exceptions":{}}']),
    [INDEX_STEP, 'exceptions-sync|--apply|--library-db|none|--config|{D}\drag-lint-lint.json' + DB_ARG])];
  Cases:= Cases + [NewCase('reconcile-project', FilesOf(['DemoU.pas', DEMO_PAS, 'DemoUse.pas', USE_PAS, 'Demo.dpr', DEMO_DPR.Replace('  DemoU in ''DemoU.pas'',~', ''),
    'Demo.dproj', DEMO_DPROJ.Replace('    <DCCReference Include="DemoU.pas"/>~', '')]), ['reconcile-project|{D}\Demo.dproj|--apply'])];
  Add('convert-apply', Conv, 'convert-apply/--unit/{D}\ConvF.pas/--rules/{D}\c.rules/--no-reindex' + WRITE);
  Cases:= Cases + [NewCase('font-replace', Form, ['font-replace|--root|{D}|--from|Arial|--to|Segoe UI|--apply'])];
  Cases:= Cases + [NewCase('repo sync-events', FilesOf(['SrcForm.pas', EVENT_SRC_PAS, 'SrcForm.dfm', 'object SrcForm: TSrcForm' + EVENT_FIELD + '      OnValidate = Query1QTYValidate~' + EVENT_FIELD_END,
    'DstForm.pas', EVENT_DST_PAS, 'DstForm.dfm', 'object DstForm: TDstForm' + EVENT_FIELD + EVENT_FIELD_END]),
    ['repo|init|--repo|{D}\e.dlrepo', 'repo|sync-events|--from|{D}\SrcForm.dfm|--to|{D}\DstForm.dfm|--apply|--repo|{D}\e.dlrepo'])];
  Cases:= Cases + [NewCase('repo setup-like', FilesOf(['SrcForm.pas', EVENT_SRC_PAS, 'SrcForm.dfm', 'object SrcForm: TSrcForm' + EVENT_FIELD + '      OnValidate = Query1QTYValidate~' + EVENT_FIELD_END,
    'DstForm.pas', EVENT_DST_PAS, 'DstForm.dfm', 'object DstForm: TDstForm' + EVENT_FIELD + EVENT_FIELD_END]),
    ['repo|setup-like|--from|{D}\SrcForm.dfm|--dataset|Query1|--to|{D}\DstForm.dfm|--to-dataset|Query1|--apply'])];
  Add('datamodule split', FolderFiles(pRepo, 'v220\DMSPLIT-APPLY'), 'datamodule/split/DmFat/--part/1/--project/{D}\App.dproj/--platform/win64' + WRITE);
  Cases:= Cases + [NewCase('register-project', FilesOf(['DemoU.pas', DEMO_PAS, 'DemoUse.pas', USE_PAS, 'Demo.dpr', DEMO_DPR, 'Demo.dproj', DEMO_DPROJ,
    'm.json', '{~  "note": "old Qzqjx text",~  "indexes": {~    "sources": [~      { "name": "Other", "path": "C:/none/Qzqjx", "note": "Qzqjx" }~    ]~  }~}~']),
    ['register-project|{D}\Demo.dproj|--manifest|{D}\m.json|--apply'])];
  Add('lint-all --fix', Demo, 'lint-all/--fix/--library-db/none' + WRITE);
  Add('lint-all --fix --project', Demo, 'lint-all/--fix/--project/{D}\Demo.dproj/--library-db/none' + WRITE);
  Add('lint-project --fix', Demo, 'lint-project/--fix/--project/{D}\Demo.dproj/--library-db/none' + WRITE);
  Add('check-ast --fix', FilesOf(['TrapU.pas', TRAP_PAS.Replace('{w}', '')]), 'check-ast/{D}\TrapU.pas/--fix/--fix-rule/length-zero-compare/--library-db/none' + UNGATED + WRITE);
  { the distance of the names is the number of extra bytes of 1, 2 or 5 words: a wrong column falls on a neighbour that looks right }
  for var Words: string in TArray<string>.Create('Qzqjx', 'Qzqjx Qzqjx', 'Qzqjx Qzqjx Qzqjx Qzqjx Qzqjx') do
  begin
    var Tag: string:= Format(' (%d)', [Length(Words.Split([' ']))]);
    var Trap: TFiles:= FilesOf(['TrapU.pas', TRAP_PAS.Replace('{w}', '{' + Words + '}')]);
    for var Rule: string in TArray<string>.Create('unused-local', 'uppercase-compare', 'multiple-statements-per-line', 'mixed-case-hex', 'length-zero-compare',
      'redundant-parentheses', 'nil-comparison', 'boolean-comparison-true', 'redundant-cast', 'reserved-word-casing', 'const-casing', 'trailing-whitespace', 'superfluous-semicolon') do
      Cases:= Cases + [NewCase('trap:' + Rule + Tag, Trap, ['lint|--file|{D}\TrapU.pas|--fix|--fix-rule|' + Rule + '|--enable|' + Rule + WRITE])];
    Add('trap:rename param' + Tag, Trap, 'rename/--kind/param/--in/{D}\TrapU.pas/--line/35/--col/14/--to/Other678' + WRITE);
    Add('trap:rename symbol' + Tag, Trap, 'rename/--kind/symbol/--name/TrapU.Fun1/--to/Fun9/--library-db/none' + WRITE);
    Add('trap:change-signature' + Tag, Trap, 'change-signature/--name/TrapU.Fun1/--add/pC: Integer=0/--library-db/none' + UNGATED + WRITE);
  end;
  Result:= nil;
  for var C: TEncCase in Cases do
  begin
    Result:= Result + [WithLineNumbers(C)];
    if C.Name.StartsWith('trap:') then Continue;
    Result:= Result + [WithLineNumbers(RichCase(C))];
    if C.Files[0].Key <> 'DemoU.pas' then Continue;
    Result:= Result + [RenamedCase(WithLineNumbers(C), 'names: ', 'Sum|Dead|TShape|Label2|TColorKind|ckRed|pA|pKind|Count|UseSum'), RenamedCase(WithLineNumbers(C), 'units: ', 'DemoU|DemoUse')];
  end;
end;

function EncFixCases(const pRepo: string): TArray<TEncCase>;
const
  BEFORE_EXT = '.fixed.pas';
begin
  Result:= nil;
  for var Dir: string in TDirectory.GetDirectories(TPath.Combine(pRepo, 'tests\autofix\fixtures')) do
    for var Fixed: string in TDirectory.GetFiles(Dir, '*' + BEFORE_EXT) do
    begin
      var Base: string:= Fixed.Substring(0, Fixed.Length - BEFORE_EXT.Length);
      var Rule: string:= ExtractFileName(Dir);
      var Name: string:= ExtractFileName(Base);
      var C: TEncCase:= NewCase('fix:' + Rule + '/' + Name, [TPair<string, string>.Create(Name + '.pas', Loaded(Base + '.pas'))], nil);
      var Step: string:= 'lint|--file|{D}\' + Name + '.pas|--fix|--fix-rule|' + Rule + WRITE;
      if TFile.Exists(Base + '.config.json') then Step:= Step + '|--config|' + Base + '.config.json';
      if TDirectory.Exists(TPath.Combine(Dir, '_rules')) then Step:= Step + '|--rules-dir|' + TPath.Combine(Dir, '_rules');
      if TFile.Exists(Base + '.extra-args') then Step:= Step + '|' + TFile.ReadAllText(Base + '.extra-args').Trim.Replace(' ', '|');
      if TFile.Exists(Base + '.db-needed') then C.Steps:= [INDEX_STEP, Step + DB_ARG]
      else C.Steps:= [Step];
      Result:= Result + [C];
      { one finding by its line: also writes a fix a batch leaves out }
      C.Name:= C.Name.Replace('fix:', 'fix1:');
      C.Steps:= Copy(C.Steps, 0, High(C.Steps)) + ['?' + Step.Replace('--fix|--fix-rule|' + Rule + WRITE, '--json|--rule|' + Rule) + (if Length(C.Steps) > 1 then DB_ARG else ''),
        C.Steps[High(C.Steps)] + '|--fix-line|{L}'];
      Result:= Result + [C];
    end;
end;

end.

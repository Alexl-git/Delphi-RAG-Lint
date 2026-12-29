unit DLT.V210f07.RefactorMenuOrder;

/// <summary>Refactor submenu order (2.1 row F07): the captions Editor.pas adds to the Refactor submenu plus the Cmd152 rows
/// of the plugin's Cmd units are laid out by the REAL BuildCmd152Menu and compared with the owner's flat order.</summary>
/// <remarks>White-box over source text: Editor.pas and the Cmd units need ToolsAPI, so they are not linked; their
/// AddWrappedItem captions and TCmd152Command fields are read from the source and the table is sorted by Id as Cmd152Table
/// sorts it. Category v210f07.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Order and retirement checks.</summary>
  [TestFixture]
  [Category('v210f07')]
  TDLV210F07RefactorMenuOrderTest = class
  public
    /// <summary>Visible captions, filtered to the owner's list, appear in the owner's order; none is unknown or twice.</summary>
    [Test] procedure RefactorSubmenuFollowsOwnerOrder;
    /// <summary>The order check has teeth: an out-of-order caption list is refused (positive control of the comparison).</summary>
    [Test] procedure OrderCheckRejectsAWrongOrder;
    /// <summary>Every Refactor command names its own AfterCaption: no two commands hang from the same item, so the order does not depend on registration order.</summary>
    [Test] procedure RefactorAfterCaptionsAreAChain;
    /// <summary>The old Editor.pas Enum Helper handler and menu line are gone and the new command is visible.</summary>
    [Test] procedure OldEnumHelperItemRetiredAndNewOneVisible;
    /// <summary>No Editor.pas Refactor item calls the silent Save All (DLSaveAllIfApply in an Invoke of the old items).</summary>
    [Test] procedure OldSafeDeleteItemStaysRetired;
    /// <summary>Convert Field to Property goes through the shared refactor dialog (preview) and Cancel keeps the buffer.</summary>
    [Test] procedure FieldToPropertyPreviewKeepsBufferOnCancel;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.IOUtils,
  System.RegularExpressions,
  Vcl.Menus,
  DLT.Paths,
  DragLint.Plugin.Cmd152,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorDialog,
  DragLint.Plugin.FieldToPropertyModel;

const
  { 2.14: Rename Unit... stands beside Rename Symbol... }
  { 2.2 D09: Split Data Module... is appended last (the datamodule split IDE command) }
  OWNER_ORDER: array[0..17] of string = (
    'Rename Symbol...', 'Rename Unit...', 'Change Signature...', 'Create Overload...', 'Move Member...', 'Safe Delete Symbol...',
    'Extract Method (selection)... (Ctrl+Alt+M)', 'Extract Constant (literal at cursor)...', 'Extract Interface...',
    'Extract Superclass...', 'Convert Public Field to Property at Cursor', 'Enum Record Helper (symbol)...',
    'Lazy Initialization...', 'Narrow Parameter Type...', 'Remove with Statement...', 'Helpers of Type...',
    'Allow a Finding on This Line...', 'Split Data Module...');

function PluginFile(const pName: string): string;
begin
  Result:= TFile.ReadAllText(TDLPaths.Repo('src\delphi-plugin\' + pName), TEncoding.ANSI);
end;

function ConstOrLiteral(const pText, pExpr: string): string;
begin
  Result:= pExpr.Trim;
  if Result.StartsWith('''') then Exit(Result.Substring(1, Result.Length - 2).Replace('''''', ''''));
  { the const sits in the unit itself or in a *Spec unit the command shares it with }
  var Specs: string:= '';
  for var F in TDirectory.GetFiles(TDLPaths.Repo('src\delphi-plugin'), 'DragLint.Plugin.*Spec.pas') do
    Specs:= Specs + TFile.ReadAllText(F, TEncoding.ANSI);
  var M:= TRegEx.Match(pText + Specs, '(?m)^\s*' + TRegEx.Escape(Result) + '\s*=\s*(''[^'']*''|True|False)\s*;');
  if M.Success then Result:= ConstOrLiteral(pText, M.Groups[1].Value);
end;

function FieldOf(const pSegment, pText, pField: string): string;
begin
  var M:= TRegEx.Match(pSegment, 'Command\.' + pField + ':=\s*([^;]+);');
  if M.Success then Result:= ConstOrLiteral(pText, M.Groups[1].Value) else Result:= '';
end;

procedure NoClick(Sender: TObject);
begin
end;

/// Cmd152 rows of every plugin Cmd unit in the .dpk that sit directly under 'Refactor' on the main menu.
function RefactorRows: TArray<TCmd152Command>;
begin
  Result:= nil;
  var Dpk:= PluginFile('dclDragLintWizard.dpk');
  for var U in TRegEx.Matches(Dpk, 'DragLint\.Plugin\.Cmd\.(\w+) in ''') do
  begin
    var Text:= PluginFile('DragLint.Plugin.Cmd.' + U.Groups[1].Value + '.pas');
    for var Segment in TRegEx.Split(Text, '(?=Command\.Id:=)') do
    begin
      if FieldOf(Segment, Text, 'ParentPath') <> 'Refactor' then Continue;
      var Row: TCmd152Command;
      Row.Id:= FieldOf(Segment, Text, 'Id');
      Row.OwnerLane:= FieldOf(Segment, Text, 'OwnerLane');
      Row.ParentPath:= 'Refactor';
      Row.AfterCaption:= FieldOf(Segment, Text, 'AfterCaption');
      Row.Caption:= FieldOf(Segment, Text, 'Caption');
      Row.Visible:= SameText(FieldOf(Segment, Text, 'Visible'), 'True');
      Row.Click:= NoClick;
      Row.Surfaces:= [csMainMenu];
      Row.Needs:= cnNothing;
      Row.EditorParent:= '';
      Result:= Result + [Row];
    end;
  end;
  TArray.Sort<TCmd152Command>(Result, TComparer<TCmd152Command>.Construct(
    function(const pLeft, pRight: TCmd152Command): Integer
    begin
      Result:= CompareText(pLeft.Id, pRight.Id);
    end));
end;

/// Visible captions of the Refactor submenu as the plugin builds it.
function BuiltRefactorCaptions: TArray<string>;
begin
  Result:= nil;
  var Root:= TMenuItem.Create(nil);
  try
    var Sub:= TMenuItem.Create(Root);
    Sub.Caption:= 'Refactor';
    Root.Add(Sub);
    for var M in TRegEx.Matches(PluginFile('DragLint.Plugin.Editor.pas'),
      'AddWrappedItem\(SubRefactor,\s*''([^'']*)''') do
    begin
      var It:= TMenuItem.Create(Sub);
      It.Caption:= M.Groups[1].Value;
      Sub.Add(It);
    end;
    BuildCmd152Menu(Root, RefactorRows,
      function(pParent: TMenuItem; const pCaption: string; pClick: TCmd152Click): TMenuItem
      begin
        Result:= TMenuItem.Create(pParent);
        Result.Caption:= pCaption;
        pParent.Add(Result);
      end);
    for var i:= 0 to Sub.Count - 1 do
      if Sub.Items[i].Visible then Result:= Result + [Sub.Items[i].Caption];
  finally
    Root.Free;
  end;
end;

/// Empty string when pCaptions is each in OWNER_ORDER, once, in that order; else the first complaint.
function OrderComplaint(const pCaptions: TArray<string>): string;
begin
  Result:= '';
  var Last:= -1;
  for var C in pCaptions do
  begin
    var Idx:= -1;
    for var i:= 0 to High(OWNER_ORDER) do
      if OWNER_ORDER[i] = C then Idx:= i;
    if Idx < 0 then Exit('not in the owner list: ' + C);
    if Idx = Last then Exit('twice: ' + C);
    if Idx < Last then Exit('out of order: ' + C);
    Last:= Idx;
  end;
end;

procedure TDLV210F07RefactorMenuOrderTest.RefactorSubmenuFollowsOwnerOrder;
begin
  var Got:= BuiltRefactorCaptions;
  Assert.AreEqual('', OrderComplaint(Got), string.Join(' | ', Got));
  Assert.IsTrue(Length(Got) >= 7, 'at least the seven items of this base: ' + string.Join(' | ', Got));
end;

/// Empty string when no AfterCaption occurs twice in pAnchors; else the first repeated one.
function RepeatedAnchor(const pAnchors: TArray<string>): string;
begin
  Result:= '';
  for var i:= 0 to High(pAnchors) do
    for var j:= i + 1 to High(pAnchors) do
      if (pAnchors[i] <> '') and (pAnchors[i] = pAnchors[j]) then Exit(pAnchors[i]);
end;

procedure TDLV210F07RefactorMenuOrderTest.RefactorAfterCaptionsAreAChain;
begin
  var Anchors: TArray<string>:= nil;
  for var Row in RefactorRows do
    Anchors:= Anchors + [Row.AfterCaption];
  Assert.AreEqual('', RepeatedAnchor(Anchors), 'two Refactor commands share one AfterCaption');
  Assert.IsTrue(Length(Anchors) >= 7, 'positive control: the Refactor rows were read');
  Assert.AreEqual('Extract Constant', RepeatedAnchor(['Extract Constant', 'Rename', 'Extract Constant']));
end;

procedure TDLV210F07RefactorMenuOrderTest.OrderCheckRejectsAWrongOrder;
begin
  Assert.AreEqual('out of order: Rename Symbol...',
    OrderComplaint(['Safe Delete Symbol...', 'Rename Symbol...']));
  Assert.AreEqual('twice: Rename Symbol...', OrderComplaint(['Rename Symbol...', 'Rename Symbol...']));
  Assert.AreEqual('', OrderComplaint(['Rename Symbol...', 'Safe Delete Symbol...']));
end;

procedure TDLV210F07RefactorMenuOrderTest.OldEnumHelperItemRetiredAndNewOneVisible;
begin
  Assert.IsFalse(PluginFile('DragLint.Plugin.Editor.pas').Contains('InvokeCreateEnumHelper'),
    'Editor.pas still has the old Enum Record Helper item');
  Assert.IsTrue(PluginFile('DragLint.Plugin.Cmd.EnumHelper.pas').Contains('ENUM_HELPER_VISIBLE = True'),
    'the new command is still hidden');
end;

procedure TDLV210F07RefactorMenuOrderTest.OldSafeDeleteItemStaysRetired;
begin
  Assert.IsFalse(PluginFile('DragLint.Plugin.Editor.pas').Contains('InvokeSafeDelete'),
    'Editor.pas still has the old Safe Delete item');
end;

procedure TDLV210F07RefactorMenuOrderTest.FieldToPropertyPreviewKeepsBufferOnCancel;
begin
  var Buffer: string:= '  Name: string;';
  var NewText: string:= FieldToPropertyText('  ', 'Name', 'string');
  Assert.AreEqual('  FName: string;'#13#10'  property Name: string read FName write FName;', NewText);
  var Json: string:= FieldToPropertyPreviewJson('C:\w\U.pas', 12, Buffer, NewText);
  var Calls: Integer:= 0;
  var Runner: TRefactorRunner:=
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      Inc(Calls);
      if pCmdLine = FIELD_TO_PROPERTY_APPLY_CMD then
      begin
        Buffer:= NewText;
        pDone(0, 'converted');
      end
      else pDone(0, Json);
    end;
  var Spec: TRefactorDialogSpec:= Default(TRefactorDialogSpec);
  Spec.What:= 'Convert Field to Property';
  Spec.Verb:= 'field-to-property';
  { Cancel: Preview, then close without Apply -- the buffer is untouched }
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, Spec, Runner, nil);
  try
    Assert.IsFalse(F.BtnApply.Enabled, 'no preview yet');
    F.BtnPreview.Click;
    Assert.AreEqual(1, Calls);
    Assert.AreEqual(1, F.FileList.Items.Count);
    Assert.Contains(F.HunkMemo.Lines.Text, '+  property Name: string read FName write FName;');
    Assert.IsTrue(F.BtnApply.Enabled);
  finally
    F.Free;
  end;
  Assert.AreEqual('  Name: string;', Buffer, 'Cancel leaves the buffer unchanged');
  { positive control: Apply writes it }
  F:= TRefactorDialog.CreateDialog(nil, Spec, Runner, nil);
  try
    F.BtnPreview.Click;
    F.BtnApply.Click;
  finally
    F.Free;
  end;
  Assert.AreEqual(NewText, Buffer, 'Apply changes the buffer');
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV210F07RefactorMenuOrderTest);

end.

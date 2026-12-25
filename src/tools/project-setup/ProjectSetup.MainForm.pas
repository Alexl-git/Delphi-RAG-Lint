unit ProjectSetup.MainForm;

{ Code-built setup form (no DFM). Plain VCL.
  EXETHEME25B: the layout is derived from the text metrics of the form font (character width, line height), never from
  fixed pixel sizes of text, so a large --ui-font or system font grows labels, edits, memos, buttons and the form
  together and nothing clips. Only spacing (margins, gaps) is a pixel constant. }

interface

uses
  System.SysUtils, System.Classes, Vcl.Forms, Vcl.Controls, Vcl.StdCtrls, Vcl.Graphics,
  Vcl.Dialogs, DRagLint.Project.ContextFile, ProjectSetup.ContextJson;

type
  /// <summary>Single form that edits and saves a project's .dlcontext.json.</summary>
  TSetupForm = class(TForm)
  private
    FProjectEdit: TEdit;
    FPlatformCombo: TComboBox;
    FConfigCombo: TComboBox;
    FDefinesMemo: TMemo;
    FSearchMemo: TMemo;
    FNamespacesMemo: TMemo;
    FLibraryDbEdit: TEdit;
    FRootsMemo: TMemo;
    FStatus: TLabel;
    FCompilerEdit: TEdit;
    FMeasure: TBitmap;
    FRowTop: Integer;
    FContentWidth: Integer;
    function TextW(const pText: string): Integer;
    function TextH: Integer;
    procedure BuildLayout;
    function AddLabelAt(const pCaption: string; pLeft, pTop: Integer): TLabel;
    procedure AddLabel(const pCaption: string);
    function AddEdit(pWidth: Integer): TEdit;
    function AddButton(const pCaption: string; pLeft, pTop: Integer): TButton;
    function AddMemo(const pCaption: string; pLines: Integer): TMemo;
    procedure FillMemo(pMemo: TMemo; const pItems: TArray<string>);
    procedure PlatformChange(pSender: TObject);
    procedure ApplyCentralDefaults;
    procedure ProjectChanged;
    procedure BrowseClick(pSender: TObject);
    procedure SaveClick(pSender: TObject);
  public
    /// <summary>Builds the form.</summary>
    /// <param name="pOwner">Component owner.</param>
    /// <param name="pProjectFile">Initial .dpr path ('' for none); an existing context is loaded.</param>
    /// <remarks>Every size of text-bearing controls comes from the form font's metrics (see the unit header), so the
    /// form fits any --ui-font; the sizes are fixed at construction.</remarks>
    constructor CreateSetup(pOwner: TComponent; const pProjectFile: string);
    /// <summary>Path currently in the project field.</summary>
    function ProjectFile: string;
  end;

implementation

uses
  System.Math, DRagLint.UI.Theme;

const
  GENERATED_BY = 'dl-project-setup 1.0';
  // Spacing only (pixels). Every text-bearing size is measured from the form font.
  MARGIN = 12;
  LABEL_GAP = 2;
  ROW_GAP = 8;
  BUTTON_PAD_X = 16;
  BUTTON_PAD_Y = 10;
  EDIT_PAD_Y = 8;
  BUTTON_GAP = 8;
  COLUMN_GAP = 20;
  // Widths in characters of '0' (the em of the form font)
  CONTENT_CHARS = 80;
  COMBO_CHARS = 26;
  COMPILER_CHARS = 26;
  // Memo heights in text lines
  LINES_DEFINES = 6;
  LINES_SEARCH = 4;
  LINES_SMALL_MEMO = 3;
  MEASURE_SAMPLE = 'Ag';
  MEASURE_EM = '0';

constructor TSetupForm.CreateSetup(pOwner: TComponent; const pProjectFile: string);
begin
  inherited CreateScaledNew(pOwner, 0);
  TDLTheme.ApplyToForm(Self); { EXETHEME25: before the controls are built, so they inherit it }
  Caption := 'dl-project-setup - project context';
  Position := poScreenCenter;
  BorderStyle := bsDialog;
  FMeasure := TBitmap.Create;
  try
    FMeasure.Canvas.Font.Assign(Font);
    BuildLayout;
  finally
    FreeAndNil(FMeasure);
  end;
  PlatformChange(nil);
  ApplyCentralDefaults;
  FProjectEdit.Text := pProjectFile;
  ProjectChanged;
end;

function TSetupForm.TextW(const pText: string): Integer;
begin
  Result := FMeasure.Canvas.TextWidth(pText);
end;

function TSetupForm.TextH: Integer;
begin
  Result := FMeasure.Canvas.TextHeight(MEASURE_SAMPLE);
end;

procedure TSetupForm.BuildLayout;
var
  Plat: string;
  Em: Integer;
  EditH: Integer;
  BtnH: Integer;
  BrowseW: Integer;
  SaveW: Integer;
  CloseW: Integer;
  ComboW: Integer;
  Col2: Integer;
  Btn: TButton;
begin
  Em := TextW(MEASURE_EM);
  FContentWidth := Em * CONTENT_CHARS;
  ComboW := Em * COMBO_CHARS;
  EditH := TextH + ScaleValue(EDIT_PAD_Y);
  BtnH := TextH + ScaleValue(BUTTON_PAD_Y);
  BrowseW := TextW('Browse...') + 2 * ScaleValue(BUTTON_PAD_X);
  SaveW := TextW('Save') + 2 * ScaleValue(BUTTON_PAD_X);
  CloseW := Max(TextW('Close') + 2 * ScaleValue(BUTTON_PAD_X), SaveW);
  BrowseW := Max(BrowseW, CloseW);
  ClientWidth := FContentWidth + 2 * ScaleValue(MARGIN);
  FRowTop := ScaleValue(MARGIN);

  AddLabel('Project file (.dpr)');
  FProjectEdit := AddEdit(FContentWidth - BrowseW - ScaleValue(BUTTON_GAP));
  Btn := AddButton('Browse...', ScaleValue(MARGIN) + FContentWidth - BrowseW, FProjectEdit.Top - (BtnH - FProjectEdit.Height) div 2);
  Btn.Width := BrowseW;
  Btn.OnClick := BrowseClick;
  FRowTop := Btn.Top + Btn.Height + ScaleValue(ROW_GAP);

  Col2 := ScaleValue(MARGIN) + ComboW + ScaleValue(COLUMN_GAP);
  FRowTop := FRowTop + Max(AddLabelAt('Target platform', ScaleValue(MARGIN), FRowTop).Height, AddLabelAt('Configuration', Col2, FRowTop).Height) + ScaleValue(LABEL_GAP);
  FPlatformCombo := TComboBox.Create(Self);
  FPlatformCombo.Parent := Self;
  FPlatformCombo.Style := csDropDownList;
  FPlatformCombo.SetBounds(ScaleValue(MARGIN), FRowTop, ComboW, EditH);
  for Plat in SetupPlatforms do
    FPlatformCombo.Items.Add(Plat);
  FPlatformCombo.ItemIndex := FPlatformCombo.Items.IndexOf('Win32');
  FPlatformCombo.OnChange := PlatformChange;

  FConfigCombo := TComboBox.Create(Self);
  FConfigCombo.Parent := Self;
  FConfigCombo.Style := csDropDown;
  FConfigCombo.SetBounds(Col2, FRowTop, ComboW, EditH);
  FConfigCombo.Items.Add('Debug');
  FConfigCombo.Items.Add('Release');
  FConfigCombo.Text := 'Debug';
  FConfigCombo.OnChange := PlatformChange;
  FRowTop := Max(FPlatformCombo.Top + FPlatformCombo.Height, FConfigCombo.Top + FConfigCombo.Height) + ScaleValue(ROW_GAP);

  FDefinesMemo := AddMemo('Conditional defines (one per line)', LINES_DEFINES);
  FSearchMemo := AddMemo('Unit search path (one per line)', LINES_SEARCH);
  FNamespacesMemo := AddMemo('Namespaces (one per line)', LINES_SMALL_MEMO);

  AddLabel('Library DB path (optional)');
  FLibraryDbEdit := AddEdit(FContentWidth);
  FRowTop := FRowTop + FLibraryDbEdit.Height + ScaleValue(ROW_GAP);

  FRootsMemo := AddMemo('RTL/VCL source roots (optional, one per line)', LINES_SMALL_MEMO);

  AddLabel('Target compiler (optional, e.g. 37; empty = default)');
  FCompilerEdit := AddEdit(Em * COMPILER_CHARS);
  FRowTop := FRowTop + FCompilerEdit.Height + ScaleValue(ROW_GAP);

  { the status line shows a path: one line, path-ellipsis, never wider than the content }
  FStatus := AddLabelAt('', ScaleValue(MARGIN), FRowTop);
  FStatus.AutoSize := False;
  FStatus.EllipsisPosition := epPathEllipsis;
  FStatus.SetBounds(ScaleValue(MARGIN), FRowTop, FContentWidth, TextH);
  FRowTop := FRowTop + FStatus.Height + ScaleValue(ROW_GAP);

  Btn := AddButton('Close', ScaleValue(MARGIN) + FContentWidth - BrowseW, FRowTop);
  Btn.Width := BrowseW;
  Btn.Cancel := True;
  Btn.ModalResult := mrCancel;
  Btn := AddButton('Save', ScaleValue(MARGIN) + FContentWidth - BrowseW - ScaleValue(BUTTON_GAP) - BrowseW, FRowTop);
  Btn.Width := BrowseW;
  Btn.OnClick := SaveClick;
  ClientHeight := FRowTop + Btn.Height + ScaleValue(MARGIN);
end;

function TSetupForm.AddLabelAt(const pCaption: string; pLeft, pTop: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Self;
  Result.AutoSize := True;
  Result.Caption := pCaption;
  Result.SetBounds(pLeft, pTop, Result.Width, Result.Height);
end;

procedure TSetupForm.AddLabel(const pCaption: string);
begin
  FRowTop := FRowTop + AddLabelAt(pCaption, ScaleValue(MARGIN), FRowTop).Height + ScaleValue(LABEL_GAP);
end;

function TSetupForm.AddEdit(pWidth: Integer): TEdit;
begin
  Result := TEdit.Create(Self);
  Result.Parent := Self;
  Result.SetBounds(ScaleValue(MARGIN), FRowTop, pWidth, TextH + ScaleValue(EDIT_PAD_Y));
end;

function TSetupForm.AddButton(const pCaption: string; pLeft, pTop: Integer): TButton;
begin
  Result := TButton.Create(Self);
  Result.Parent := Self;
  Result.Caption := pCaption;
  Result.SetBounds(pLeft, pTop, TextW(pCaption) + 2 * ScaleValue(BUTTON_PAD_X), TextH + ScaleValue(BUTTON_PAD_Y));
end;

function TSetupForm.AddMemo(const pCaption: string; pLines: Integer): TMemo;
begin
  AddLabel(pCaption);
  Result := TMemo.Create(Self);
  Result.Parent := Self;
  Result.ScrollBars := ssVertical;
  Result.SetBounds(ScaleValue(MARGIN), FRowTop, FContentWidth, pLines * TextH + ScaleValue(EDIT_PAD_Y));
  FRowTop := FRowTop + Result.Height + ScaleValue(ROW_GAP);
end;

procedure TSetupForm.FillMemo(pMemo: TMemo; const pItems: TArray<string>);
var
  Item: string;
begin
  pMemo.Lines.Clear;
  for Item in pItems do
    pMemo.Lines.Add(Item);
end;

function TSetupForm.ProjectFile: string;
begin
  Result := Trim(FProjectEdit.Text);
end;

procedure TSetupForm.PlatformChange(pSender: TObject);
begin
  FillMemo(FDefinesMemo, DefaultDefines(FPlatformCombo.Text, FConfigCombo.Text));
  FillMemo(FNamespacesMemo, DefaultNamespaces(FPlatformCombo.Text));
end;

procedure TSetupForm.ApplyCentralDefaults;
var
  Def: TContextDefaults;
  Lib: TLibraryDefault;
begin
  if not TryLoadContextDefaults(Def) then
    Exit;
  if FPlatformCombo.Items.IndexOf(Def.PlatformName) >= 0 then
    FPlatformCombo.ItemIndex := FPlatformCombo.Items.IndexOf(Def.PlatformName);
  if Def.Config <> '' then
    FConfigCombo.Text := Def.Config;
  FCompilerEdit.Text := Def.TargetCompiler;
  for Lib in Def.Libraries do
    if SameText(Lib.PlatformName, FPlatformCombo.Text) then
    begin
      FLibraryDbEdit.Text := Lib.LibraryDb;
      FillMemo(FRootsMemo, Lib.LibraryRoots);
    end;
  PlatformChange(nil);
end;

procedure TSetupForm.ProjectChanged;
var
  Ctx: TProjectContext;
begin
  FStatus.Caption := '';
  if (ProjectFile <> '') and TryLoadProjectContext(ContextFileFor(ProjectFile), Ctx) then
  begin
    if FPlatformCombo.Items.IndexOf(Ctx.PlatformName) >= 0 then
      FPlatformCombo.ItemIndex := FPlatformCombo.Items.IndexOf(Ctx.PlatformName);
    FConfigCombo.Text := Ctx.Config;
    FillMemo(FDefinesMemo, Ctx.Defines);
    FillMemo(FSearchMemo, Ctx.SearchPath);
    FillMemo(FNamespacesMemo, Ctx.Namespaces);
    FLibraryDbEdit.Text := Ctx.LibraryDb;
    FCompilerEdit.Text := Ctx.TargetCompiler;
    FillMemo(FRootsMemo, Ctx.LibraryRoots);
    FStatus.Caption := 'Loaded ' + ContextFileFor(ProjectFile);
  end;
end;

procedure TSetupForm.BrowseClick(pSender: TObject);
var
  Dlg: TOpenDialog;
begin
  Dlg := TOpenDialog.Create(Self);
  try
    Dlg.Filter := 'Delphi project (*.dpr)|*.dpr|All files|*.*';
    if Dlg.Execute then
    begin
      FProjectEdit.Text := Dlg.FileName;
      ProjectChanged;
    end;
  finally
    Dlg.Free;
  end;
end;

procedure TSetupForm.SaveClick(pSender: TObject);
var
  Ctx: TProjectContext;
begin
  if (ProjectFile = '') or not FileExists(ProjectFile) then
  begin
    FStatus.Caption := 'Choose an existing .dpr first.';
    Exit;
  end;
  Ctx := Default(TProjectContext);
  Ctx.Schema := CONTEXT_SCHEMA;
  Ctx.GeneratedBy := GENERATED_BY;
  Ctx.Project := ExpandFileName(ProjectFile);
  Ctx.SourceFile := Ctx.Project;
  Ctx.SourceSha1 := FileSha1Hex(Ctx.Project);
  Ctx.PlatformName := FPlatformCombo.Text;
  Ctx.Config := Trim(FConfigCombo.Text);
  Ctx.Defines := SplitLines(FDefinesMemo.Text);
  Ctx.SearchPath := SplitLines(FSearchMemo.Text);
  Ctx.Namespaces := SplitLines(FNamespacesMemo.Text);
  Ctx.LibraryDb := Trim(FLibraryDbEdit.Text);
  Ctx.TargetCompiler := Trim(FCompilerEdit.Text);
  Ctx.LibraryRoots := SplitLines(FRootsMemo.Text);
  SaveProjectContext(Ctx, ContextFileFor(Ctx.Project));
  FStatus.Caption := 'Saved ' + ContextFileFor(Ctx.Project);
end;

end.

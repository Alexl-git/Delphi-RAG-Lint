unit DRagLint.Console.ProjectBar;

/// <summary>The top bar of the DL Console: project file, index database, engine line.</summary>
/// <remarks>A frame of its own so that history and "remembered project" (slice S2-E) change this unit only. It
/// asks nothing of the engine: the window wires its three events to the engine questions.</remarks>

interface

uses
  System.Classes,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls;

type
  /// <summary>Project, database and engine line.</summary>
  TDLProjectBar = class(TFrame)
    pnlProject: TPanel;
    lblProject: TLabel;
    lblDb: TLabel;
    lblEngine: TStaticText;
    lblRecent: TLabel;
    cboRecent: TComboBox;
    edtProject: TEdit;
    edtDb: TEdit;
    btnProject: TButton;
    btnDb: TButton;
    btnOpen: TButton;
    btnEngine: TButton;
    /// <summary>Opens the recent project the user picked.</summary>
    /// <param name="Sender">The recent projects box.</param>
    procedure cboRecentChange(Sender: TObject);
    /// <summary>Picks a project file and opens it.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnProjectClick(Sender: TObject);
    /// <summary>Opens the project typed into the box.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnOpenClick(Sender: TObject);
    /// <summary>Picks another index database.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnDbClick(Sender: TObject);
    /// <summary>Tells the window that the database changed.</summary>
    /// <param name="Sender">The database box.</param>
    procedure edtDbChange(Sender: TObject);
    /// <summary>Asks the window to look for the engine again.</summary>
    /// <param name="Sender">The button.</param>
    procedure btnEngineClick(Sender: TObject);
    /// <summary>The Enter key opens the project while the project box has the focus.</summary>
    /// <param name="Sender">The box.</param>
    procedure EditEnter(Sender: TObject);
    /// <summary>Elsewhere the Enter key opens nothing.</summary>
    /// <param name="Sender">The box.</param>
    procedure EditExit(Sender: TObject);
  strict private
    FOnOpenProject: TNotifyEvent;
    FOnDbChange: TNotifyEvent;
    FOnReloadEngine: TNotifyEvent;
    function GetProject: string;
    procedure SetProject(const pValue: string);
    function GetDb: string;
    procedure SetDb(const pValue: string);
    function GetEngineText: string;
    procedure SetEngineText(const pValue: string);
    procedure SetRecent(const pValue: TArray<string>);
  public
    /// <summary>The projects the box offers, newest first; picking one opens it (OnOpenProject).</summary>
    property Recent: TArray<string> write SetRecent;  // dl:ok write-only-property@f862 -- REVIEWED 2026-12-18 CONSOLELINT: deliberate: the box is the state; the caller only pushes the list in
    /// <summary>The project file in the box.</summary>
    property Project: string read GetProject write SetProject;
    /// <summary>The index database in the box.</summary>
    property Db: string read GetDb write SetDb;
    /// <summary>The engine line: version and path, a notice, or what was tried.</summary>
    property EngineText: string read GetEngineText write SetEngineText;
    /// <summary>Raised when the user asks to open the project in the box (Open, Enter, or after Browse).</summary>
    property OnOpenProject: TNotifyEvent read FOnOpenProject write FOnOpenProject;
    /// <summary>Raised whenever the database box changes, by the user or by the window.</summary>
    property OnDbChange: TNotifyEvent read FOnDbChange write FOnDbChange;
    /// <summary>Raised when the user asks for the engine to be looked up again.</summary>
    property OnReloadEngine: TNotifyEvent read FOnReloadEngine write FOnReloadEngine;
  end;

implementation

{$R *.dfm}

uses
  DRagLint.Console.Ui;

procedure TDLProjectBar.btnProjectClick(Sender: TObject);
var
  Path: string;
begin
  if not PickPath(Self, edtProject.Text, False, Path) then
    Exit;
  edtProject.Text := Path;
  if Assigned(FOnOpenProject) then
    FOnOpenProject(Self);
end;

procedure TDLProjectBar.btnOpenClick(Sender: TObject);
begin
  if Assigned(FOnOpenProject) then
    FOnOpenProject(Self);
end;

procedure TDLProjectBar.btnDbClick(Sender: TObject);
var
  Path: string;
begin
  if PickPath(Self, edtDb.Text, False, Path) then
    edtDb.Text := Path;
end;

procedure TDLProjectBar.edtDbChange(Sender: TObject);
begin
  if Assigned(FOnDbChange) then
    FOnDbChange(Self);
end;

procedure TDLProjectBar.SetRecent(const pValue: TArray<string>);
begin
  cboRecent.Items.BeginUpdate;
  try
    cboRecent.Items.Clear;
    cboRecent.Items.AddStrings(pValue);
  finally
    cboRecent.Items.EndUpdate;
  end;
  cboRecent.ItemIndex := -1;
end;

procedure TDLProjectBar.cboRecentChange(Sender: TObject);
begin
  if cboRecent.ItemIndex < 0 then
    Exit;
  edtProject.Text := cboRecent.Items[cboRecent.ItemIndex];
  if Assigned(FOnOpenProject) then
    FOnOpenProject(Self);
end;

procedure TDLProjectBar.btnEngineClick(Sender: TObject);
begin
  if Assigned(FOnReloadEngine) then
    FOnReloadEngine(Self);
end;

procedure TDLProjectBar.EditEnter(Sender: TObject);
begin
  btnOpen.Default := Sender = edtProject;
end;

procedure TDLProjectBar.EditExit(Sender: TObject);
begin
  btnOpen.Default := False;
end;

function TDLProjectBar.GetProject: string;
begin
  Result := edtProject.Text;
end;

procedure TDLProjectBar.SetProject(const pValue: string);
begin
  edtProject.Text := pValue;
end;

function TDLProjectBar.GetDb: string;
begin
  Result := edtDb.Text;
end;

procedure TDLProjectBar.SetDb(const pValue: string);
begin
  edtDb.Text := pValue;
end;

function TDLProjectBar.GetEngineText: string;
begin
  Result := lblEngine.Caption;
end;

procedure TDLProjectBar.SetEngineText(const pValue: string);
begin
  lblEngine.Caption := pValue;
end;

end.

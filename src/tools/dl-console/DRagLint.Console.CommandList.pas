unit DRagLint.Console.CommandList;

/// <summary>The left part of the DL Console: the filter box and the verb tree of the engine's commands.</summary>
/// <remarks>A frame of its own so that the verb tree (slice S2-B) and anything after it change this unit only. It
/// shows forms from DRagLint.Console.Model and reports the choice by index into the array it was given.</remarks>

interface

uses
  System.Classes,
  Vcl.ComCtrls,
  Vcl.Controls,
  Vcl.ExtCtrls,
  Vcl.Forms,
  Vcl.StdCtrls,
  DRagLint.Console.Model;

type
  /// <summary>Reports the command the user picked.</summary>
  /// <param name="pSender">The command list.</param>
  /// <param name="pIndex">Index into the array given to SetForms.</param>
  TDLPickEvent = procedure(pSender: TObject; pIndex: Integer) of object;

  /// <summary>Filter box and verb tree.</summary>
  TDLCommandList = class(TFrame)
    pnlCommands: TPanel;
    lblFilter: TLabel;
    edtFilter: TEdit;
    trvCommands: TTreeView;
    /// <summary>Narrows the command list.</summary>
    /// <param name="Sender">The filter box.</param>
    procedure edtFilterChange(Sender: TObject);
    /// <summary>Reports the selected command; a group node reports nothing.</summary>
    /// <param name="Sender">The tree.</param>
    /// <param name="Node">The node now selected.</param>
    procedure trvCommandsChange(Sender: TObject; Node: TTreeNode);
  strict private
    FForms: TArray<TDLCommandForm>;
    FOnPick: TDLPickEvent;
    procedure FillList;
  public
    /// <summary>Shows these commands, narrowed by the filter box.</summary>
    /// <param name="pForms">All commands, in help order. The frame keeps its own copy.</param>
    procedure SetForms(const pForms: TArray<TDLCommandForm>);
    /// <summary>Selects one command as a click would: the filter is cleared, its group opens, OnPick fires.</summary>
    /// <param name="pIndex">Index into the array given to SetForms.</param>
    procedure SelectForm(pIndex: Integer);
    /// <summary>Raised when the user picks a command.</summary>
    property OnPick: TDLPickEvent read FOnPick write FOnPick;
  end;

implementation

{$R *.dfm}

uses
  System.SysUtils,
  DRagLint.Console.Catalog;

procedure TDLCommandList.SetForms(const pForms: TArray<TDLCommandForm>);
begin
  FForms := pForms;
  FillList;
end;

procedure TDLCommandList.SelectForm(pIndex: Integer);
var
  Node: TTreeNode;
begin
  edtFilter.Text := '';
  Node := trvCommands.Items.GetFirstNode;
  while Node <> nil do
  begin
    if NativeInt(Node.Data) = pIndex + 1 then
    begin
      Node.MakeVisible;
      if trvCommands.Selected = Node then
        trvCommandsChange(trvCommands, Node)
      else
        trvCommands.Selected := Node;
      Exit;
    end;
    Node := Node.GetNext;
  end;
end;

procedure TDLCommandList.FillList;
var
  Group: TDLGroup;
  Node: TTreeNode;
  I: Integer;
  Filter: string;
begin
  Filter := Trim(edtFilter.Text);
  trvCommands.Items.BeginUpdate;
  try
    trvCommands.Items.Clear;
    for Group in BuildGroups(FForms, Filter) do
    begin
      Node := trvCommands.Items.Add(nil, Format('%s (%d)', [Group.Name, Length(Group.Items)]));
      for I in Group.Items do
        trvCommands.Items.AddChildObject(Node, FForms[I].Title, Pointer(I + 1));  // Data = index + 1: nil is a group
    end;
    if Filter <> '' then
      trvCommands.FullExpand;  // a search shows its hits, not closed folders
  finally
    trvCommands.Items.EndUpdate;
  end;
end;

procedure TDLCommandList.edtFilterChange(Sender: TObject);
begin
  FillList;
end;

procedure TDLCommandList.trvCommandsChange(Sender: TObject; Node: TTreeNode);
begin
  if (Node <> nil) and (Node.Data <> nil) and Assigned(FOnPick) then
    FOnPick(Self, NativeInt(Node.Data) - 1);
end;
end.

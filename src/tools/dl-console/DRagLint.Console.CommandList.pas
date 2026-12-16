unit DRagLint.Console.CommandList;

/// <summary>The left part of the DL Console: the filter box and the list of the engine's commands.</summary>
/// <remarks>A frame of its own so that the verb tree (slice S2-B) and anything after it change this unit only. It
/// shows forms from DRagLint.Console.Model and reports the choice by index into the array it was given.</remarks>

interface

uses
  System.Classes,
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

  /// <summary>Filter box and command list.</summary>
  TDLCommandList = class(TFrame)
    pnlCommands: TPanel;
    lblFilter: TLabel;
    edtFilter: TEdit;
    lstCommands: TListBox;
    /// <summary>Narrows the command list.</summary>
    /// <param name="Sender">The filter box.</param>
    procedure edtFilterChange(Sender: TObject);
    /// <summary>Reports the selected command.</summary>
    /// <param name="Sender">The list.</param>
    procedure lstCommandsClick(Sender: TObject);
  strict private
    FForms: TArray<TDLCommandForm>;
    FShown: TArray<Integer>;
    FOnPick: TDLPickEvent;
    procedure FillList;
  public
    /// <summary>Shows these commands, narrowed by the filter box.</summary>
    /// <param name="pForms">All commands, in help order. The frame keeps its own copy.</param>
    procedure SetForms(const pForms: TArray<TDLCommandForm>);
    /// <summary>Raised when the user picks a command.</summary>
    property OnPick: TDLPickEvent read FOnPick write FOnPick;
  end;

implementation

{$R *.dfm}

uses
  System.StrUtils,
  System.SysUtils;

procedure TDLCommandList.SetForms(const pForms: TArray<TDLCommandForm>);
begin
  FForms := pForms;
  FillList;
end;

procedure TDLCommandList.FillList;
var
  I: Integer;
  Filter: string;
begin
  Filter := Trim(edtFilter.Text);
  FShown := nil;
  lstCommands.Items.BeginUpdate;
  try
    lstCommands.Clear;
    for I := 0 to High(FForms) do
      if (Filter = '') or ContainsText(FForms[I].Title, Filter) or ContainsText(FForms[I].Help, Filter) then
      begin
        FShown := FShown + [I];
        lstCommands.Items.Add(FForms[I].Title);
      end;
  finally
    lstCommands.Items.EndUpdate;
  end;
end;

procedure TDLCommandList.edtFilterChange(Sender: TObject);
begin
  FillList;
end;

procedure TDLCommandList.lstCommandsClick(Sender: TObject);
begin
  if (lstCommands.ItemIndex >= 0) and Assigned(FOnPick) then
    FOnPick(Self, FShown[lstCommands.ItemIndex]);
end;

end.

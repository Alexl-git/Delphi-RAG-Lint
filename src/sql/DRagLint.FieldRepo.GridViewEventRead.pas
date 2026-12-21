unit DRagLint.FieldRepo.GridViewEventRead;

{ drag-lint 1.69 -- lane TT-DFM-EVENTS (owner ruling 2026-12-15; design 2026-11-16-tabletools-into-dl-design.md section
  13.2): the handler code behind the view events a grid read found (DRagLint.FieldRepo.GridRead), as rows of
  DL_GRID_VIEW_EVENTS (DRagLint.FieldRepo.GridViewEvents). The whole body is taken word for word. The names it uses that the
  form or its unit declares go with it; repo gen-events checks them in the form it writes to. Nothing is written here.

  Tests: tests\dltester\areas\v169ttdfmevents. }

interface

uses
  System.SysUtils,
  DRagLint.FieldRepo.DfmReadCalc,
  DRagLint.FieldRepo.GridRead;

const
  /// <summary>Separator of TFrViewEvent.Names (DL_GRID_VIEW_EVENTS.FORM_NAMES).</summary>
  VIEW_EVENT_NAME_SEPARATOR = ';';

/// <summary>Fills pForm.ViewEvents with the code of every view event DL reads (FR_VIEW_EVENTS).</summary>
/// <param name="pForm">What ReadGridForm found. Its ViewEvents are replaced, TableName left ''; Warnings gets one line per
/// event that is not stored: an event DL does not read, no unit, a handler the unit lacks, one that cannot be read (compiler
/// directives, a nested routine), an empty one, and one whose code DL generated (it came from the repository).</param>
/// <param name="pUnitFile">The form unit; a file that does not exist = no unit.</param>
/// <remarks>
/// An event named in Warnings stays in View.Events, so a stored row of it is not taken for deleted.
/// <!-- drag-lint:auto BEGIN -->
/// <para>Called from: DRagLint.CLI.RepoGridRead.RunOptions (DRagLint.CLI.RepoGridRead.pas), DRagLint.FieldRepo.DfmReadPlan.TDfmRead.ReadViewEvents (DRagLint.FieldRepo.DfmReadPlan.pas)</para>
/// <para>Calls: Default, DRagLint.FieldRepo.DfmReadCalc.TDfmrUnit.Create, DRagLint.FieldRepo.DfmReadCalc.TDfmrUnit.WholeBody, DRagLint.FieldRepo.GridViewEventRead.FormDeclaredNames, DRagLint.FieldRepo.GridViewEventRead.OwnNames, DRagLint.FieldRepo.GridViewEventRead.UnreadWhy, DRagLint.FieldRepo.GridViewEvents.EventParamNames, DRagLint.FieldRepo.GridViewEvents.FindViewEventType</para>
/// <para>Touches: file system</para>
/// <seealso cref="DRagLint.FieldRepo.DfmReadCalc.TDfmrUnit.Create"/>
/// <seealso cref="DRagLint.FieldRepo.DfmReadCalc.TDfmrUnit.WholeBody"/>
/// <seealso cref="DRagLint.FieldRepo.GridViewEventRead.FormDeclaredNames"/>
/// <seealso cref="DRagLint.FieldRepo.GridViewEventRead.OwnNames"/>
/// <seealso cref="DRagLint.FieldRepo.GridViewEventRead.UnreadWhy"/>
/// <!-- drag-lint:auto END -->
/// </remarks>
procedure ReadViewEventCode(var pForm: TFrGridReadForm; const pUnitFile: string);

/// <summary>The names a form and its unit declare: the components, the members of the form class and every type, constant,
/// variable and routine of the unit.</summary>
/// <param name="pUnit">The parsed unit; nil = the components only.</param>
/// <param name="pFormClass">The form class.</param>
/// <param name="pComponents">Component names of the DFM.</param>
/// <returns>The names as they are declared, the components first; a name of an ancestor class or a used unit is not among
/// them.</returns>
function FormDeclaredNames(pUnit: TDfmrUnit; const pFormClass: string; const pComponents: TArray<string>): TArray<string>;

implementation

uses
  System.StrUtils,
  System.IOUtils,
  System.Generics.Collections,
  DRagLint.FieldRepo.GridModel,
  DRagLint.FieldRepo.GridViewEvents;

{ The components, then what the unit declares: types, constants, variables, routines, members of the form class. }
function FormDeclaredNames(pUnit: TDfmrUnit; const pFormClass: string; const pComponents: TArray<string>): TArray<string>;
var
  VName: string;
begin
  Result := pComponents;
  if pUnit <> nil then
    for VName in pUnit.DeclaredNames(pFormClass) do
      if not MatchText(VName, Result) then
        Result := Result + [VName];
end;

{ The names of pUsed that pDeclared holds, in the spelling of the declaration, sorted. }
function OwnNames(const pUsed, pDeclared: TArray<string>): string;
var
  VName: string;
  VOwn: TArray<string>;
begin
  VOwn := nil;
  for VName in pDeclared do
    if MatchText(VName, pUsed) then
      VOwn := VOwn + [VName];
  TArray.Sort<string>(VOwn);
  Result := string.Join(VIEW_EVENT_NAME_SEPARATOR, VOwn);
end;

function UnreadWhy(const pBody: TDfmrWholeBody): string;
begin
  Result := if pBody.Blocked <> '' then pBody.Blocked else if pBody.Text = '' then 'the handler is empty' else '';
end;

procedure ReadViewEventCode(var pForm: TFrGridReadForm; const pUnitFile: string);
var
  VUnit: TDfmrUnit;
  VView: TFrGridReadView;
  VAssigned: TFrColumnEvent;
  VType: TFrViewEventType;
  VBody: TDfmrWholeBody;
  VRow: TFrViewEvent;
  VDeclared: TArray<string>;
  VWhy: string;
  VAny: Boolean;
begin
  pForm.ViewEvents := nil;
  VAny := False;
  for VView in pForm.Views do
    VAny := VAny or (Length(VView.Events) > 0);
  if not VAny then // nothing to read: the unit is not parsed
    Exit;
  VUnit := if TFile.Exists(pUnitFile) then TDfmrUnit.Create(pUnitFile) else nil;
  try
    VDeclared := FormDeclaredNames(VUnit, pForm.FormClass, pForm.Components);
    for VView in pForm.Views do
      for VAssigned in VView.Events do
      begin
        VBody := Default(TDfmrWholeBody);
        if not FindViewEventType(VAssigned.Event, VType) then
          VWhy := 'DL does not read this view event'
        else if VUnit = nil then
          VWhy := 'the form has no unit'
        else
        begin
          VBody := VUnit.WholeBody(pForm.FormClass, VAssigned.Handler, EventParamNames(VType.Params));
          VWhy := UnreadWhy(VBody);
        end;
        if VWhy <> '' then
        begin
          pForm.Warnings := pForm.Warnings + [VView.ViewName + '.' + VAssigned.Event + ' = ' + VAssigned.Handler
            + ' not stored: ' + VWhy];
          Continue;
        end;
        VRow.FormName := pForm.FormName;
        VRow.ViewName := VView.ViewName;
        VRow.Event := VType.Event;
        VRow.TableName := '';
        VRow.Code := VBody.Text;
        VRow.Names := OwnNames(VBody.Names, VDeclared);
        pForm.ViewEvents := pForm.ViewEvents + [VRow];
      end;
  finally
    VUnit.Free;
  end;
end;

end.

unit DLT.V314treerep.Meaning;

/// <summary>2.14 TREEREP314, point 1. `diff --meaning` names the existing uses that reach another declaration after a change, because a new
/// name hides the old one or because the uses list decides differently.</summary>
/// <remarks>RED on the engine before: the flag is unknown, every check that expects an answer fails. The fixture is one program in two states
/// (old, new) with a small library; both states compile with dcc32. A use is marked at the end of its line. SAME marks are the silent cases: a
/// name whose old meaning was moved, an override, an alias of one type, a local name, a call that did not exist. Category v314treerep.</remarks>

interface

uses
  System.JSON,
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One fixture tree in two states, compared once.</summary>
  [TestFixture]
  [Category('v314treerep')]
  TDLTV314treerepMeaningTest = class
  strict private
    FRec: TC4Rec;
    FFx: TC4Fx;
    FDoc: TJSONObject;
    function Hit(const pMark: string; out pCause: string): Boolean;
    procedure CheckMarks(const pMarks: array of string; const pCause: string);
    function Diff(const pOld, pNew: string; const pExtra: array of string; out pText: string): Integer;
  public
    /// <summary>Indexes both states once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V314treerepMeaningCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T4cs5.Common;

const
  AREA = 'v314treerep';
  FIXTURE = 'tests\dltester\areas\v314treerep\fixture\';
  NONE = 'none';
  EXIT_FINDINGS = 1;
  { marks at the end of a line of the new state, by the cause that must stand there }
  NEW_NAME: array[0..6] of string = ('new_function', 'new_project_function', 'new_member_bare', 'new_member_function', 'new_member', 'moved_line', 'with_name');
  NEW_OVERLOAD: array[0..0] of string = ('new_overload');
  ADDED: array[0..0] of string = ('added_unit');
  ORDER: array[0..3] of string = ('order_function', 'order_type', 'order_project', 'order_section');
  SILENT: array[0..19] of string = ('same_function', 'moved_function', 'alias_type', 'alias_value', 'rest_name', 'calm_name', 'new_call', 'override_member', 'local_name',
    'same_overload', 'empty_brackets', 'edited_call', 'alias_twice', 'alias_moved', 'own_type', 'twin_old', 'twin_new', 'more_arguments', 'generic_name', 'hidden_routine');

{ Whether a finding names the line that ends in the mark, and its cause. }
function TDLTV314treerepMeaningTest.Hit(const pMark: string; out pCause: string): Boolean;
begin
  Result:= False;
  pCause:= 'mark not found';
  for var FilePath: string in TDirectory.GetFiles(FFx.P('new'), '*.pas') do
  begin
    var Lines: TArray<string>:= TFile.ReadAllLines(FilePath);
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].EndsWith('// ' + pMark) then
      begin
        pCause:= '';
        for var Item: TJSONValue in FDoc.GetValue<TJSONArray>('findings') do
          for var Use: TJSONValue in Item.GetValue<TJSONArray>('uses') do
            if SameText(TPath.GetFileName(Use.GetValue<string>('file')), TPath.GetFileName(FilePath)) and (Use.GetValue<Integer>('line') = I + 1) then
            begin
              pCause:= pCause + Item.GetValue<string>('cause') + ' ';
              Result:= True;
            end;
        pCause:= pCause.Trim;
        Exit;
      end;
  end;
end;

{ '' = no finding may stand on the line. }
procedure TDLTV314treerepMeaningTest.CheckMarks(const pMarks: array of string; const pCause: string);
begin
  for var Mark: string in pMarks do
  begin
    var Cause: string:= 'no answer';
    if FDoc <> nil then Hit(Mark, Cause);
    FRec.Add(Mark, Cause = pCause, Format('expected "%s", got "%s"', [pCause, Cause]));
  end;
end;

function TDLTV314treerepMeaningTest.Diff(const pOld, pNew: string; const pExtra: array of string; out pText: string): Integer;
begin
  var Args: TArray<string>:= ['diff', '--db', FFx.P(pOld), '--db', FFx.P(pNew), '--meaning'];
  for var Extra: string in pExtra do Args:= Args + [Extra];
  var Answer: TDLProcResult:= S5Go(FFx, FFx.Work, Args);
  pText := Answer.StdOut;
  Result:= Answer.ExitCode;
end;

procedure TDLTV314treerepMeaningTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFx:= TC4Fx.Create(AREA);
  try
    for var Folder: string in ['lib', 'old', 'new'] do FFx.CopyFixture(FIXTURE + Folder, Folder);
    var Library_: string:= FFx.P('lib.sqlite');
    S5Go(FFx, FFx.Work, ['index', FFx.P('lib'), '--deep', '--db', Library_, '--library-db', NONE]);
    for var State: string in ['old', 'new'] do
      S5Go(FFx, FFx.Work, ['index', FFx.P(State), '--deep', '--db', FFx.P(State + '.sqlite'), '--library-db', Library_]);
    S5Go(FFx, FFx.Work, ['index', FFx.P('new'), '--deep', '--db', FFx.P('bare.sqlite'), '--library-db', NONE]);
    var Json: string;
    var Code: Integer:= Diff('old.sqlite', 'new.sqlite', ['--json'], Json);
    FDoc:= TJSONObject.ParseJSONValue(Json) as TJSONObject;
    FRec.Add('exit_findings', Code = EXIT_FINDINGS, IntToStr(Code));
    CheckMarks(NEW_NAME, 'new-name');
    CheckMarks(NEW_OVERLOAD, 'new-overload');
    CheckMarks(ADDED, 'unit-added-to-uses');
    CheckMarks(ORDER, 'uses-order');
    CheckMarks(SILENT, '');
    var Text: string;
    Diff('old.sqlite', 'new.sqlite', [], Text);
    FRec.Add('text_names_the_call', Text.Contains('MrFunc.pas:14:3') and Text.Contains('before: LibA.Pick') and Text.Contains('now:    MrTools.Pick'), Text);
    FRec.Add('order_only_is_a_note', Text.Contains('note: ') and Text.Contains('MrCalm.pas: the uses list has another order'), Text);
    FRec.Add('order_with_finding_no_note', not Text.Contains('MrOrder.pas: the uses list') and Text.Contains('MrOrder.pas:'), Text);
    Code:= Diff('new.sqlite', 'new.sqlite', [], Text);
    FRec.Add('same_state_is_clean', (Code = 0) and Text.Contains('Summary: 0 findings'), Text);
    Diff('old.sqlite', 'bare.sqlite', [], Text);
    FRec.Add('no_library_no_guess', not Text.Contains('now:    LibB.') and Text.Contains('Summary: '), Text);
    S5Go(FFx, FFx.Work, ['index', FFx.P('old'), '--deep', '--db', FFx.P('oldbare.sqlite'), '--library-db', NONE]);
    Diff('oldbare.sqlite', 'bare.sqlite', ['--json'], Json);
    FRec.Add('unknown_is_counted', Json.Contains('"not_known"') and not Json.Contains('"not_known": 0') and not Json.Contains('LibA.Pick'), Json);
  finally
    FreeAndNil(FDoc);
    FreeAndNil(FFx);
  end;
end;

procedure TDLTV314treerepMeaningTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV314treerepMeaningTest.V314treerepMeaningCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V314treerepMeaningCheck', ['exit_findings', 'new_function', 'new_project_function', 'new_member_bare', 'new_member_function', 'new_member',
    'moved_line', 'new_overload', 'added_unit', 'order_function', 'order_type', 'order_project', 'order_section', 'same_function', 'moved_function', 'alias_type',
    'alias_value', 'rest_name', 'calm_name', 'new_call', 'override_member', 'local_name', 'same_overload', 'empty_brackets', 'edited_call', 'alias_twice', 'alias_moved', 'own_type', 'twin_old', 'twin_new', 'more_arguments', 'generic_name', 'hidden_routine', 'with_name', 'text_names_the_call',
    'order_only_is_a_note', 'order_with_finding_no_note', 'same_state_is_clean', 'no_library_no_guess', 'unknown_is_counted']);
  TDUnitX.RegisterTestFixture(TDLTV314treerepMeaningTest);

end.

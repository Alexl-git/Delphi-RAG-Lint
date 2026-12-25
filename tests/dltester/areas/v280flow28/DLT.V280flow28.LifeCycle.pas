unit DLT.V280flow28.LifeCycle;

/// <summary>2.8 FLOW28. `drag-lint flow` follows what a library call runs in the project: the events of a form and its
/// destructor, the Execute, Synchronize and OnTerminate of a thread, the events of a dataset and of its data source, the
/// handler of a button or an action. Links that are only a guess stand in a block of their own, and --min-confidence leaves
/// them out. call-path, shortest_path and get_neighbors take the links on request; without it their answers do not change.</summary>
/// <remarks>RED on the base: every row but the keep_ ones. Every firing case has a silent one beside it: a form, a dataset
/// without handlers, a control with the same method, a suspended thread. Category v280flow28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The verb flow on forms, threads and datasets.</summary>
  [TestFixture]
  [Category('v280flow28')]
  TDLTV280flow28Test = class
  strict private
    FRec: TC4Rec;
    procedure CheckLinks(const pFx: TC4Fx; const pDb: string);
    procedure CheckConfidence(const pFx: TC4Fx; const pDb: string);
    procedure CheckPath(const pFx: TC4Fx; const pDb: string);
    procedure CheckMcp(const pFx: TC4Fx; const pDb: string);
    procedure CheckWithLibrary(const pFx: TC4Fx; const pFrom: string);
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V280flow28Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

type
  { One routine: a pattern the answer must have, and one it must not have; '' = no such check. }
  TLinkCase = record
    Id: string;
    From: string;
    Must: string;
    MustNot: string;
  end;

const
  OUT_HEAD = 2500; { characters of an output shown in a failure message }
  SERVE_MS = 180000;
  LIBRARY_LINK = '(?m)^\s+(form|thread|data) ';     { any link of the new kinds }

  CASES: array[0..42] of TLinkCase = (
    (Id: 'form_create'; From: 'CreateDialog'; Must: '(?m)^  form    Create / OnCreate -> uDialog\.TfrmDialog\.FormCreate  uDialog\.pas:\d+  \[line \d+\](  \.\.)?\r?$'; MustNot: 'FormShow|low'),
    (Id: 'form_create_app'; From: 'CreateByApp'; Must: 'form    CreateForm / OnCreate -> uDialog\.TfrmDialog\.FormCreate '; MustNot: 'FormShow|low'),
    (Id: 'form_create_inherited'; From: 'CreateEx'; Must: 'Create / OnCreate -> uDialog\.TfrmDialog\.FormCreate '; MustNot: 'low'),
    (Id: 'form_show_overridden'; From: 'CreateEx'; Must: 'Show / OnShow -> uDialogEx\.TfrmDialogEx\.ExShow '; MustNot: 'FormShow'),
    (Id: 'form_none'; From: 'CreatePlain'; Must: 'TfrmShell\.CreatePlain  uShell'; MustNot: LIBRARY_LINK),
    (Id: 'form_modal'; From: 'ShowModally'; Must: '(?m)^  form    ShowModal / OnShow -> uDialog\.TfrmDialog\.FormShow  uDialog\.pas:\d+  \[line \d+\](  \.\.)?\r?$'; MustNot: 'FormCreate|FormDestroy'),
    (Id: 'form_modal_end'; From: 'ShowModally'; Must: '(?s)OnCloseQuery -> .*FormCloseQuery .*  medium  \(when it is closed\).*OnClose -> .*FormClose '; MustNot: ''),
    (Id: 'form_show'; From: 'ShowIt'; Must: 'Show / OnShow -> uDialog\.TfrmDialog\.FormShow .*  medium  \(when it was hidden\)'; MustNot: 'FormClose|FormHide'),
    (Id: 'form_below'; From: 'ShowIt'; Must: '(?s)candidates, not sure:.*Show / OnShow -> uDialogEx\.TfrmDialogEx\.ExShow .*  low '; MustNot: ''),
    (Id: 'form_visible'; From: 'MakeVisible'; Must: 'Visible / OnShow -> uDialog\.TfrmDialog\.FormShow .*  medium'; MustNot: 'FormHide'),
    (Id: 'form_hide'; From: 'HideIt'; Must: 'Visible / OnHide -> uDialog\.TfrmDialog\.FormHide .*  medium'; MustNot: 'FormShow'),
    (Id: 'control_show'; From: 'ShowButton'; Must: 'TfrmShell\.ShowButton  uShell'; MustNot: LIBRARY_LINK),
    (Id: 'form_close_self'; From: 'uDialog.TfrmDialog.CloseSelf'; Must: '(?s)Close / OnCloseQuery -> uDialog\.TfrmDialog\.FormCloseQuery .*Close / OnClose -> uDialog\.TfrmDialog\.FormClose '; MustNot: 'FormShow'),
    (Id: 'form_modal_result'; From: 'uDialog.TfrmDialog.EndModal'; Must: 'ModalResult / OnClose -> uDialog\.TfrmDialog\.FormClose .*  medium  \(when it is shown modally\)'; MustNot: ''),
    (Id: 'form_modal_none'; From: 'uDialog.TfrmDialog.EndNothing'; Must: 'EndNothing  uDialog'; MustNot: LIBRARY_LINK),
    (Id: 'form_with_control'; From: 'uDialog.TfrmDialog.CloseMemo'; Must: 'CloseMemo  uDialog'; MustNot: LIBRARY_LINK),
    (Id: 'form_free'; From: 'FreeIt'; Must: '(?s)Free / OnDestroy -> uDialog\.TfrmDialog\.FormDestroy .*Free / Destroy -> uDialog\.TfrmDialog\.Destroy '; MustNot: 'FormClose'),
    (Id: 'form_free_nil'; From: 'NilIt'; Must: 'FreeAndNil / OnDestroy -> uDialog\.TfrmDialog\.FormDestroy '; MustNot: ''),
    (Id: 'form_release'; From: 'ReleaseIt'; Must: 'Release / OnDestroy -> uDialog\.TfrmDialog\.FormDestroy .*\(after the current messages\)'; MustNot: ''),
    (Id: 'form_base_local'; From: 'BaseLocal'; Must: 'ShowModal / OnShow -> uDialog\.TfrmDialog\.FormShow '; MustNot: '\?'),
    (Id: 'form_with'; From: 'WithDialog'; Must: 'ShowModal / OnShow -> uDialog\.TfrmDialog\.FormShow '; MustNot: ''),
    (Id: 'form_unknown'; From: 'ShowAny'; Must: 'form    ShowModal -> \?  \[line \d+\]  \(the form is only known at run time: AForm\)'; MustNot: 'FormShow'),
    (Id: 'thread_start'; From: 'StartWorker'; Must: '(?m)^  thread  Create / Execute -> uWorker\.TWorker\.Execute  uWorker\.pas:\d+  \[line \d+\]  \(on its own thread\)'; MustNot: 'low|medium'),
    (Id: 'thread_suspended'; From: 'StartSuspended'; Must: 'TfrmShell\.StartSuspended  uShell'; MustNot: LIBRARY_LINK),
    (Id: 'thread_when'; From: 'StartWhen'; Must: 'Create / Execute -> uWorker\.TWorker\.Execute .*  medium  \(unless ASuspended\)'; MustNot: ''),
    (Id: 'thread_resume'; From: 'StartResumed'; Must: 'Resume / Execute -> uWorker\.TWorker\.Execute '; MustNot: 'Create / Execute'),
    (Id: 'thread_terminate'; From: 'StartResumed'; Must: 'thread  Resume / OnTerminate -> uShell\.TfrmShell\.WorkerDone .*\(when the thread ends, on the main thread\)'; MustNot: ''),
    (Id: 'thread_free'; From: 'FreeWorker'; Must: 'Free / Destroy -> uWorker\.TWorker\.Destroy '; MustNot: 'Execute'),
    (Id: 'thread_own_start'; From: 'uWorker.TOwnWorker.Create'; Must: 'Create / Execute -> uWorker\.TOwnWorker\.Execute '; MustNot: ''),
    (Id: 'thread_own_waits'; From: 'uWorker.TLazyWorker.Create'; Must: 'TLazyWorker\.Create  uWorker'; MustNot: LIBRARY_LINK),
    (Id: 'thread_other_resume'; From: 'PlayerResume'; Must: '(?m)^  call    uLog\.TPlayer\.Resume '; MustNot: LIBRARY_LINK),
    (Id: 'thread_sync'; From: 'uWorker.TWorker.Execute'; Must: '(?m)^  thread  Synchronize -> uWorker\.TWorker\.UpdateView  uWorker\.pas:\d+  \[line \d+\]  \(waits for the main thread\)'; MustNot: 'medium|low|callback'),
    (Id: 'thread_queue'; From: 'uWorker.TWorker.Execute'; Must: 'thread  Queue -> uWorker\.TWorker\.UpdateLater .*\(later, on the main thread\)'; MustNot: ''),
    (Id: 'thread_sync_static'; From: 'SyncOther'; Must: 'thread  TThread\.Synchronize -> uShell\.TfrmShell\.Refreshed .*\(waits for the main thread\)'; MustNot: 'medium'),
    (Id: 'thread_queue_lambda'; From: 'QueueLambda'; Must: 'uLog\.LogLine .*\(later, on the main thread\)'; MustNot: 'may run later'),
    (Id: 'data_open'; From: 'uData.TdmData.OpenOrders'; Must: '(?s)data    Open / BeforeOpen -> uData\.TdmData\.qryOrdersBeforeOpen .*AfterOpen .*AfterScroll -> .*AfterScroll .*\(when it has rows\)'; MustNot: 'Post|New|low'),
    (Id: 'data_source'; From: 'uData.TdmData.OpenOrders'; Must: 'data    Open / dsOrders\.OnDataChange -> uData\.TdmData\.dsOrdersDataChange '; MustNot: ''),
    (Id: 'data_active'; From: 'uData.TdmData.ActivateOrders'; Must: 'Active / BeforeOpen -> uData\.TdmData\.qryOrdersBeforeOpen '; MustNot: 'Post'),
    (Id: 'data_close'; From: 'uData.TdmData.CloseOrders'; Must: 'CloseOrders  uData'; MustNot: 'BeforeOpen|Post|AfterScroll'),
    (Id: 'data_post'; From: 'uData.TdmData.PostOrders'; Must: '(?s)Post / BeforePost -> .*\]  if qryOrders\.State in .*Post / AfterPost -> uData\.TdmData\.qryOrdersAfterPost '; MustNot: 'Open|low'),
    (Id: 'data_with'; From: 'uData.TdmData.EditOrders'; Must: '(?s)Append / OnNewRecord -> uData\.TdmData\.qryOrdersNewRecord .*Post / AfterPost -> '; MustNot: 'BeforeOpen'),
    (Id: 'data_none'; From: 'uData.TdmData.OpenPlain'; Must: 'OpenPlain  uData'; MustNot: LIBRARY_LINK),
    (Id: 'data_unknown'; From: 'uData.TdmData.SaveAny'; Must: 'data    Post -> \?  \[line \d+\]  \(the dataset is only known at run time: ADataSet\)'; MustNot: 'qryOrders'));

  MORE: array[0..5] of TLinkCase = (
    (Id: 'data_code'; From: 'uData.TdmData.PostCode'; Must: 'data    Post / AfterPost -> uData\.TdmData\.HandlePost '; MustNot: 'qryOrders'),
    (Id: 'data_move'; From: 'uData.TdmData.MoveOrders'; Must: 'Next / AfterScroll -> uData\.TdmData\.qryOrdersAfterScroll .*while not qryOrders\.EOF'; MustNot: 'Post .*(medium|high)|Open'),
    (Id: 'data_remote'; From: 'OpenRemote'; Must: 'Open / BeforeOpen -> uData\.TdmData\.qryOrdersBeforeOpen '; MustNot: 'low'),
    (Id: 'data_stream'; From: 'uData.TdmData.CloseFile'; Must: 'CloseFile  uData'; MustNot: LIBRARY_LINK + '|->'),
    (Id: 'click'; From: 'ClickRun'; Must: '(?m)^  event   Click / OnClick -> uShell\.TfrmShell\.btnRunClick  uShell\.pas:\d+  \[line \d+\]'; MustNot: 'low|medium'),
    (Id: 'action'; From: 'RunAction'; Must: 'event   Execute / OnExecute -> uShell\.TfrmShell\.actPrintExecute '; MustNot: 'btnRun'));

  FIELDS: array[0..35] of TLinkCase = (
    (Id: 'fld_write'; From: 'uFields.TfrmFields.WriteField'; Must: '(?s)data    AsFloat / OnValidate -> uFields\.TfrmFields\.qryItemsAmountValidate .*AsFloat / OnChange -> uFields\.TfrmFields\.qryItemsAmountChange '; MustNot: 'NoteChange|low|\?'),
    (Id: 'fld_source'; From: 'uFields.TfrmFields.WriteField'; Must: 'data    AsFloat / dsItems\.OnDataChange -> uFields\.TfrmFields\.dsItemsDataChange '; MustNot: ''),
    (Id: 'fld_value'; From: 'uFields.TfrmFields.WriteValue'; Must: 'Value / OnChange -> uFields\.TfrmFields\.qryItemsAmountChange '; MustNot: 'low'),
    (Id: 'fld_by_name'; From: 'uFields.TfrmFields.WriteByName'; Must: 'AsFloat / OnChange -> uFields\.TfrmFields\.qryItemsAmountChange '; MustNot: 'low|NoteChange'),
    (Id: 'fld_indexed'; From: 'uFields.TfrmFields.WriteIndexed'; Must: 'OnChange -> uFields\.TfrmFields\.qryItemsAmountChange '; MustNot: 'low|NoteChange'),
    (Id: 'fld_with'; From: 'uFields.TfrmFields.WriteWith'; Must: 'AsInteger / OnValidate -> uFields\.TfrmFields\.qryItemsAmountValidate '; MustNot: 'low|NoteChange'),
    (Id: 'fld_clear'; From: 'uFields.TfrmFields.ClearField'; Must: 'Clear / OnChange -> uFields\.TfrmFields\.qryItemsAmountChange '; MustNot: 'low'),
    (Id: 'fld_plain'; From: 'uFields.TfrmFields.WritePlain'; Must: 'dsItems\.OnDataChange'; MustNot: 'AmountChange|NoteChange|Validate|\?'),
    (Id: 'fld_other'; From: 'uFields.TfrmFields.WriteOther'; Must: 'dsItems\.OnDataChange'; MustNot: 'AmountChange|NoteChange|Validate|\?'),
    (Id: 'fld_spin'; From: 'uFields.TfrmFields.WriteSpin'; Must: 'WriteSpin  uFields'; MustNot: LIBRARY_LINK),
    (Id: 'fld_read'; From: 'uFields.TfrmFields.ReadField'; Must: 'ReadField  uFields'; MustNot: LIBRARY_LINK),
    (Id: 'fld_text'; From: 'uFields.TfrmFields.WriteText'; Must: 'data    Text / OnSetText -> uFields\.TfrmFields\.qryItemsNoteSetText '; MustNot: 'NoteChange|low'),
    (Id: 'fld_display'; From: 'uFields.TfrmFields.ReadText'; Must: 'data    DisplayText / OnGetText -> uFields\.TfrmFields\.qryItemsNoteGetText '; MustNot: 'SetText|NoteChange'),
    (Id: 'fld_any_name'; From: 'uFields.TfrmFields.WriteAnyName'; Must: 'data    AsFloat -> \?  \[line \d+\]  \(the field is only known at run time: AName\)'; MustNot: 'AmountChange'),
    (Id: 'fld_any_set'; From: 'uFields.TfrmFields.WriteAnySet'; Must: 'data    AsFloat -> \?  \[line \d+\]  \(the dataset is only known at run time: ADataSet\)'; MustNot: 'AmountChange'),
    (Id: 'fld_any_none'; From: 'uFields.TfrmFields.WriteAnyNone'; Must: 'WriteAnyNone  uFields'; MustNot: LIBRARY_LINK),
    (Id: 'post_next'; From: 'uFields.TfrmFields.MoveEdited'; Must: '(?s)Next / BeforePost -> uFields\.TfrmFields\.qryItemsBeforePost .*  medium  \(when the row was changed\).*Next / AfterPost -> '; MustNot: 'low'),
    (Id: 'post_saved'; From: 'uFields.TfrmFields.MoveSaved'; Must: 'Post / BeforePost -> '; MustNot: 'Next / BeforePost'),
    (Id: 'post_first'; From: 'uFields.TfrmFields.MoveFirst'; Must: '(?s)candidates, not sure:.*First / BeforePost -> uFields\.TfrmFields\.qryItemsBeforePost .*  low  \(a guess: only when a row is still being edited\)'; MustNot: 'Next / BeforePost'),
    (Id: 'post_close'; From: 'uFields.TfrmFields.CloseEdited'; Must: 'Close / BeforeCancel -> uFields\.TfrmFields\.qryItemsBeforeCancel .*  low '; MustNot: 'Close / BeforePost'),
    (Id: 'post_append'; From: 'uFields.TfrmFields.AppendTwo'; Must: 'Append / BeforePost -> uFields\.TfrmFields\.qryItemsBeforePost .*  medium  \(when the row was changed\)'; MustNot: ''),
    (Id: 'size_form'; From: 'uFields.TfrmFields.Widen'; Must: 'form    Width / OnResize -> uFields\.TfrmFields\.FormResize .*  medium  \(when its size changes\)'; MustNot: 'pnlSide'),
    (Id: 'size_align'; From: 'uFields.TfrmFields.AlignSide'; Must: 'event   Align / OnResize -> uFields\.TfrmFields\.pnlSideResize .*  medium  \(when its size changes\)'; MustNot: 'FormResize'),
    (Id: 'size_bounds'; From: 'uFields.TfrmFields.BoundSide'; Must: 'event   SetBounds / OnResize -> uFields\.TfrmFields\.pnlSideResize '; MustNot: 'FormResize'),
    (Id: 'size_plain'; From: 'uFields.TfrmFields.WidenPlain'; Must: 'WidenPlain  uFields'; MustNot: LIBRARY_LINK + '|event '),
    (Id: 'exec_none'; From: 'uFields.TfrmFields.RunPlain'; Must: 'RunPlain  uFields'; MustNot: LIBRARY_LINK + '|\?'),
    (Id: 'exec_event'; From: 'uFields.TfrmFields.RunDone'; Must: 'data    ExecSQL / AfterExecute -> uFields\.TfrmFields\.qryDoneAfterExecute '; MustNot: 'low'),
    (Id: 'fld_edit_control'; From: 'uFields.TfrmFields.SetEdit'; Must: 'SetEdit  uFields'; MustNot: LIBRARY_LINK),
    (Id: 'post_case_arms'; From: 'uFields.TfrmFields.SaveByKind'; Must: 'Post / BeforePost -> '; MustNot: 'when the row was changed|when nothing was changed'),
    (Id: 'fld_in_calc'; From: 'uFields.TfrmFields.CalcItems'; Must: 'CalcItems  uFields'; MustNot: LIBRARY_LINK),
    (Id: 'fld_calc'; From: 'uFields.TfrmFields.WritePlain'; Must: 'data    AsFloat / OnCalcFields -> uFields\.TfrmFields\.CalcItems .*  medium  \(when AutoCalcFields is on\)'; MustNot: 'AmountChange'),
    (Id: 'fld_param'; From: 'uFields.TfrmFields.SetParam'; Must: 'SetParam  uFields'; MustNot: LIBRARY_LINK + '|\?'),
    (Id: 'post_browsing'; From: 'uFields.TfrmFields.AddWhenBrowsing'; Must: 'AddWhenBrowsing  uFields'; MustNot: 'BeforePost|AfterPost'),
    (Id: 'post_either'; From: 'uFields.TfrmFields.EditOrAppend'; Must: 'Post / BeforePost -> '; MustNot: 'medium  \(when the row was changed\)|Edit / BeforePost'),
    (Id: 'post_either_2'; From: 'uFields.TfrmFields.AppendOrEdit'; Must: 'Post / BeforePost -> '; MustNot: 'Append / BeforePost.*medium|Append / BeforeCancel'),
    (Id: 'post_case'; From: 'uFields.TfrmFields.CaseEdit'; Must: 'Post / BeforePost -> '; MustNot: 'Append / BeforePost.*medium|Append / BeforeCancel'));

  { a project whose index holds the library unit as well }
  WITH_LIB: array[0..4] of TLinkCase = (
    (Id: 'lib_module'; From: 'uOwn.TdmOwn.MakeIt'; Must: 'form    CreateForm / OnCreate -> uOwn\.TdmOwn\.OwnCreate '; MustNot: 'Classes\.TDataModule|TComponent'),
    (Id: 'lib_sync'; From: 'uOwn.TOwnThread.Execute'; Must: 'thread  Synchronize -> uOwn\.TOwnThread\.ShowState .*\(waits for the main thread\)'; MustNot: 'medium|low'),
    (Id: 'lib_queue'; From: 'uOwn.TOwnThread.Execute'; Must: 'thread  Queue -> uOwn\.TOwnThread\.ShowLater .*\(later, on the main thread\)'; MustNot: ''),
    (Id: 'lib_start'; From: 'uOwn.TdmOwn.StartIt'; Must: 'thread  Create / Execute -> uOwn\.TOwnThread\.Execute '; MustNot: 'low'),
    (Id: 'lib_resume'; From: 'uOwn.TdmOwn.ResumeIt'; Must: 'thread  Resume / Execute -> uOwn\.TOwnThread\.Execute '; MustNot: 'Create / Execute'));

procedure Judge(const pRec: TC4Rec; const pId, pText, pMust, pMustNot: string);
begin
  pRec.Add(pId, ((pMust = '') or C4Rx(pText, pMust)) and ((pMustNot = '') or not C4Rx(pText, pMustNot)), Copy(pText, 1, OUT_HEAD));
end;

function Outcome(const pRes: TC4Res): string;
begin
  Result:= pRes.Out + ' exit=' + IntToStr(pRes.Code);
end;

procedure TDLTV280flow28Test.CheckLinks(const pFx: TC4Fx; const pDb: string);

  procedure CheckOne(const pCase: TLinkCase);
  begin
    var From: string:= if pCase.From.Contains('.') then pCase.From else 'uShell.TfrmShell.' + pCase.From;
    var R: TC4Res:= pFx.Run(['flow', '--from', From, '--depth', '1', '--only-project', '--db', pDb]);
    Judge(FRec, pCase.Id, R.Out, pCase.Must, pCase.MustNot);
  end;

begin
  for var C: TLinkCase in CASES do CheckOne(C);
  for var C: TLinkCase in MORE do CheckOne(C);
  for var C: TLinkCase in FIELDS do CheckOne(C);
end;

procedure TDLTV280flow28Test.CheckWithLibrary(const pFx: TC4Fx; const pFrom: string);
begin
  TDirectory.CreateDirectory(pFx.P('lib'));
  for var F: string in TDirectory.GetFiles(pFrom) do TFile.Copy(F, pFx.P('lib\' + ExtractFileName(F)));
  var Db: string:= pFx.P('lib.sqlite');
  var R: TC4Res:= pFx.Run(['index', '--project', pFx.P('lib\WithLib.dpr'), '--db', Db, '--library-db', 'none']);
  FRec.Add('keep_index_lib', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
  for var C: TLinkCase in WITH_LIB do
  begin
    R:= pFx.Run(['flow', '--from', C.From, '--depth', '1', '--db', Db]);
    Judge(FRec, C.Id, R.Out, C.Must, C.MustNot);
  end;
end;

procedure TDLTV280flow28Test.CheckConfidence(const pFx: TC4Fx; const pDb: string);
const
  FROM = 'uShell.TfrmShell.ShowIt';
begin
  var R: TC4Res:= pFx.Run(['flow', '--from', FROM, '--min-confidence', 'medium', '--db', pDb]);
  Judge(FRec, 'min_medium', Outcome(R), '(?s)FormShow .*1 link\(s\) of lower confidence left out.* exit=0', 'candidates|ExShow');
  R:= pFx.Run(['flow', '--from', FROM, '--min-confidence', 'high', '--db', pDb]);
  Judge(FRec, 'min_high', Outcome(R), '(?s)left out.* exit=0', 'FormShow|ExShow');
  R:= pFx.Run(['flow', '--from', 'uShell.TfrmShell.ShowAny', '--min-confidence', 'high', '--db', pDb]);
  Judge(FRec, 'min_keeps_unknown', Outcome(R), 'ShowModal -> \?', 'left out');
  R:= pFx.Run(['flow', '--from', FROM, '--min-confidence', 'sure', '--db', pDb]);
  Judge(FRec, 'min_wrong_word', Outcome(R), '(?s)min-confidence.*high.* exit=2', '->');
  R:= pFx.Run(['flow', '--from', FROM, '--to', 'uDialogEx.TfrmDialogEx.ExShow', '--min-confidence', 'medium', '--db', pDb]);
  Judge(FRec, 'min_search', Outcome(R), '(?s)no way from .* exit=1', '');
  R:= pFx.Run(['flow', '--from', FROM, '--json', '--db', pDb]);
  Judge(FRec, 'json_candidate', R.Out, '(?s)"confidence"\s*:\s*"low"[^{}]*("target"\s*:\s*\{[^{}]*\}[^{}]*)?"candidate"\s*:\s*true', '(?s)"confidence"\s*:\s*"medium"[^{}]*"target"\s*:\s*\{[^{}]*\}[^{}]*"candidate"');
  R:= pFx.Run(['flow', '--from', 'uShell.TfrmShell.StartWorker', '--json', '--db', pDb]);
  Judge(FRec, 'json_thread', R.Out, '(?s)"kind"\s*:\s*"thread".*"runs"\s*:\s*"thread"', '');
end;

procedure TDLTV280flow28Test.CheckPath(const pFx: TC4Fx; const pDb: string);
const
  FROM = 'uShell.TfrmShell.OpenRemote';
  GOAL = 'uData.TdmData.qryOrdersBeforeOpen';
begin
  var R: TC4Res:= pFx.Run(['call-path', '--from', FROM, '--to', GOAL, '--db', pDb]);
  Judge(FRec, 'keep_path_without', Outcome(R), '(?s)^no path from .* exit=1', '');
  R:= pFx.Run(['call-path', '--from', FROM, '--to', GOAL, '--run-time', '--db', pDb]);
  Judge(FRec, 'path_with', Outcome(R), '(?s)uShell\.TfrmShell\.OpenRemote -> uData\.TdmData\.qryOrdersBeforeOpen.* exit=0', 'no path');
  R:= pFx.Run(['call-path', '--from', FROM, '--to', GOAL, '--run-time', '--json', '--db', pDb]);
  Judge(FRec, 'path_json', Outcome(R), '(?s)"found"\s*:\s*true.*"path"\s*:\s*\[\s*"uShell\.TfrmShell\.OpenRemote".*"links"\s*:.*"kind"\s*:\s*"data"', '');
  R:= pFx.Run(['call-path', '--from', 'uData.TdmData.OpenPlain', '--to', GOAL, '--run-time', '--db', pDb]);
  Judge(FRec, 'path_none', Outcome(R), '(?s)no path from .* exit=1', '');
end;

procedure TDLTV280flow28Test.CheckMcp(const pFx: TC4Fx; const pDb: string);
const
  SHORTEST = '{"jsonrpc":"2.0","id":%d,"method":"tools/call","params":{"name":"shortest_path","arguments":{"from":"uShell.TfrmShell.OpenRemote","to":"uData.TdmData.qryOrdersBeforeOpen"%s}}}';
  NEIGHBORS = '{"jsonrpc":"2.0","id":%d,"method":"tools/call","params":{"name":"get_neighbors","arguments":{"qname":"uShell.TfrmShell.OpenRemote"%s}}}';
  FLOW = '{"jsonrpc":"2.0","id":%d,"method":"tools/call","params":{"name":"flow","arguments":{"from":"uShell.TfrmShell.ShowIt"%s}}}';
var
  R: TT4fRpcResult;

  function Text(pId: Integer): string;
  begin
    var V: TJSONValue:= R.ResultOf(pId);
    Result:= if V = nil then '' else V.ToJSON;
  end;

begin
  var Lines: TArray<string>:= [
    '{"jsonrpc":"2.0","id":0,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}',
    Format(SHORTEST, [1, '']), Format(SHORTEST, [2, ',"run_time":true']),
    Format(NEIGHBORS, [3, '']), Format(NEIGHBORS, [4, ',"run_time":true']),
    Format(FLOW, [5, ',"min_confidence":"medium"'])];
  R:= TT4fRpc.McpSession(TS2.Exe, pFx.Work, TT4fDb.Guard(pDb), Lines, [], SERVE_MS);
  Judge(FRec, 'keep_mcp_path', Text(1), 'found.*false', 'links');
  Judge(FRec, 'mcp_path', Text(2), 'found.*true.*links.*data', 'isError":true');
  Judge(FRec, 'keep_mcp_neighbors', Text(3), 'neighbors', 'run_time|qryOrdersBeforeOpen');
  Judge(FRec, 'mcp_neighbors', Text(4), 'neighbors.*run_time_links.*qryOrdersBeforeOpen', 'isError":true');
  Judge(FRec, 'mcp_min_confidence', Text(5), 'FormShow', 'ExShow|isError":true');
end;

procedure TDLTV280flow28Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v280flow28');
  try
    var From: string:= TDLPaths.Repo('tests\dltester\areas\v280flow28\fixture');
    TDirectory.CreateDirectory(Fx.P('src'));
    for var F: string in TDirectory.GetFiles(From) do TFile.Copy(F, Fx.P('src\' + ExtractFileName(F)));
    var Db: string:= Fx.P('life.sqlite');
    var R: TC4Res:= Fx.Run(['index', '--project', Fx.P('src\LifeDemo.dpr'), '--db', Db, '--library-db', 'none']);
    FRec.Add('keep_index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    CheckLinks(Fx, Db);
    CheckConfidence(Fx, Db);
    CheckPath(Fx, Db);
    CheckMcp(Fx, Db);
    CheckWithLibrary(Fx, TPath.Combine(From, 'withlib'));
  finally
    Fx.Free;
  end;
end;

procedure TDLTV280flow28Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV280flow28Test.V280flow28Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['keep_index', 'keep_index_lib', 'min_medium', 'min_high', 'min_keeps_unknown', 'min_wrong_word', 'min_search', 'json_candidate', 'json_thread',
    'keep_path_without', 'path_with', 'path_json', 'path_none', 'keep_mcp_path', 'mcp_path', 'keep_mcp_neighbors', 'mcp_neighbors',
    'mcp_min_confidence'];
  for var C: TLinkCase in CASES do Result:= Result + [C.Id];
  for var C: TLinkCase in MORE do Result:= Result + [C.Id];
  for var C: TLinkCase in FIELDS do Result:= Result + [C.Id];
  for var C: TLinkCase in WITH_LIB do Result:= Result + [C.Id];
end;

initialization
  TC4Registry.Add('V280flow28Check', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV280flow28Test);

end.

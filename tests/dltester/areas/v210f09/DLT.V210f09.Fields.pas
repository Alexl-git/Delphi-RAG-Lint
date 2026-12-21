unit DLT.V210f09.Fields;

/// <summary>Lazy Initialization dialog (2.1 row F09): the field list (DragLint.Plugin.LazyInitFields) turned into the
/// engine command line by the shared dialog model, and the headless dialog form driven with it.</summary>
/// <remarks>Category v210f09. The form is created headless with a stub runner that answers a canned preview.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Fields, command line and the dialog with the lazy-init fields.</summary>
  [TestFixture]
  [Category('v210f09')]
  TDLV210F09Test = class
  public
    /// <summary>Unit name of a .pas path; others give ''.</summary>
    [Test] procedure UnitNameFromFile;
    /// <summary>With a unit open the scope starts at --unit and the line reads `lazy-init --unit Foo`.</summary>
    [Test] procedure UnitScopeCommandLine;
    /// <summary>--all with a blank unit: `lazy-init --all`; nothing else is added.</summary>
    [Test] procedure AllScopeCommandLine;
    /// <summary>Routine name and defer reach the line in field order.</summary>
    [Test] procedure RoutineAndDeferCommandLine;
    /// <summary>No open unit: the scope starts at --all.</summary>
    [Test] procedure NoUnitStartsAtAll;
    /// <summary>The combos offer exactly the engine flags (the value IS the flag), defer also offers blank.</summary>
    [Test] procedure CombosOfferEngineFlags;
    /// <summary>Headless dialog: Preview shows the files, Apply is enabled, Apply runs the preview's apply_cmd verbatim.</summary>
    [Test] procedure DialogPreviewThenApply;
    /// <summary>Headless dialog: editing the unit after Preview disables Apply again.</summary>
    [Test] procedure EditAfterPreviewDisablesApply;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  Vcl.Forms,
  Vcl.StdCtrls,
  DragLint.Plugin.RefactorDialogModel,
  DragLint.Plugin.RefactorDialog,
  DragLint.Plugin.LazyInitFields;

const
  PREVIEW_JSON =
    '{"schema":"refactor-preview/1","verb":"lazy-init","target":"Foo","files":[{"path":"C:\\x\\Foo.pas","encoding":"ansi",'
    + '"hunks":[{"old_start":10,"old_lines":2,"new_start":10,"new_lines":8,"text":"@@ -10,2 +10,8 @@\n+procedure EnsureFooInitialized;"}]}],'
    + '"apply_cmd":"drag-lint lazy-init --unit Foo --apply --project X.dproj"}';

function SpecWith(const pUnit: string): TRefactorDialogSpec;
begin
  Result:= Default(TRefactorDialogSpec);
  Result.Title:= 'drag-lint: Lazy Initialization';
  Result.What:= 'Lazy Initialization';
  Result.Verb:= 'lazy-init';
  Result.ExePath:= 'C:\dl\drag-lint.exe';
  Result.FixedArgs:= ['--db', 'C:\db\p.sqlite'];
  Result.Fields:= LazyInitFields(pUnit);
end;

function ValuesOf(const pSpec: TRefactorDialogSpec): TArray<string>;
begin
  Result:= nil;
  for var F: TRefactorField in pSpec.Fields do Result:= Result + [F.Value];
end;

procedure TDLV210F09Test.UnitNameFromFile;
begin
  Assert.AreEqual('Foo', UnitNameOfFile('C:\src\Foo.pas'));
  Assert.AreEqual('', UnitNameOfFile('C:\src\Foo.dpr'));
  Assert.AreEqual('', UnitNameOfFile(''));
end;

procedure TDLV210F09Test.UnitScopeCommandLine;
begin
  var S: TRefactorDialogSpec:= SpecWith('Foo');
  Assert.AreEqual('--unit', S.Fields[0].Value);
  Assert.AreEqual('"C:\dl\drag-lint.exe" lazy-init --db C:\db\p.sqlite --unit Foo --preview-json', BuildPreviewCmdLine(S, ValuesOf(S)));
end;

procedure TDLV210F09Test.AllScopeCommandLine;
begin
  var S: TRefactorDialogSpec:= SpecWith('Foo');
  var V: TArray<string>:= ValuesOf(S);
  V[0]:= '--all';
  V[1]:= '';
  Assert.AreEqual('"C:\dl\drag-lint.exe" lazy-init --db C:\db\p.sqlite --all --preview-json', BuildPreviewCmdLine(S, V));
end;

procedure TDLV210F09Test.RoutineAndDeferCommandLine;
begin
  var S: TRefactorDialogSpec:= SpecWith('Foo');
  var V: TArray<string>:= ValuesOf(S);
  V[2]:= 'EnsureFoo';
  V[3]:= '--defer';
  Assert.AreEqual('"C:\dl\drag-lint.exe" lazy-init --db C:\db\p.sqlite --unit Foo --name EnsureFoo --defer --preview-json',
    BuildPreviewCmdLine(S, V));
end;

procedure TDLV210F09Test.NoUnitStartsAtAll;
begin
  var S: TRefactorDialogSpec:= SpecWith('');
  Assert.AreEqual('--all', S.Fields[0].Value);
  Assert.AreEqual('"C:\dl\drag-lint.exe" lazy-init --db C:\db\p.sqlite --all --preview-json', BuildPreviewCmdLine(S, ValuesOf(S)));
end;

procedure TDLV210F09Test.CombosOfferEngineFlags;
begin
  var F: TArray<TRefactorField>:= LazyInitFields('Foo');
  Assert.AreEqual('--unit|--all', string.Join('|', F[0].Items));
  Assert.AreEqual('|--defer', string.Join('|', F[3].Items));
  Assert.AreEqual('', F[3].Value, 'defer is off until chosen');
  Assert.AreEqual('--name', F[2].Flag);
end;

procedure TDLV210F09Test.DialogPreviewThenApply;
begin
  var Calls: TArray<string>:= nil;
  var Runner: TRefactorRunner:=
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      Calls:= Calls + [pCmdLine];
      if Length(Calls) = 1 then pDone(0, PREVIEW_JSON) else pDone(0, 'applied');
    end;
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, SpecWith('Foo'), Runner, nil);
  try
    Assert.IsFalse(F.BtnApply.Enabled, 'no preview yet');
    F.BtnPreview.Click;
    Assert.AreEqual('"C:\dl\drag-lint.exe" lazy-init --db C:\db\p.sqlite --unit Foo --preview-json', Calls[0]);
    Assert.AreEqual(1, F.FileList.Items.Count);
    Assert.IsTrue(F.BtnApply.Enabled, 'positive control: a non-refused preview enables Apply');
    F.BtnApply.Click;
    Assert.AreEqual(2, Integer(Length(Calls)));
    Assert.AreEqual('drag-lint lazy-init --unit Foo --apply --project X.dproj', Calls[1]);
  finally
    F.Free;
  end;
end;

procedure TDLV210F09Test.EditAfterPreviewDisablesApply;
begin
  var Runner: TRefactorRunner:=
    procedure(const pCmdLine: string; pStallMs: Integer; const pDone: TRefactorRunnerDone)
    begin
      pDone(0, PREVIEW_JSON);
    end;
  var F: TRefactorDialog:= TRefactorDialog.CreateDialog(nil, SpecWith('Foo'), Runner, nil);
  try
    F.BtnPreview.Click;
    Assert.IsTrue(F.BtnApply.Enabled);
    F.SetFieldValue(1, 'Bar');
    Assert.IsFalse(F.BtnApply.Enabled, 'the preview was for Foo, not Bar');
  finally
    F.Free;
  end;
end;
initialization
  TDUnitX.RegisterTestFixture(TDLV210F09Test);

end.
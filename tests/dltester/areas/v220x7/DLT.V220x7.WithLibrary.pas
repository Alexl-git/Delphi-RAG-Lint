unit DLT.V220x7.WithLibrary;

/// <summary>2.2 lane X7: a receiver inside a `with` block whose target -- or whose with member -- has a LIBRARY
/// type. Delphi's with scope shadows only the names the target's type really has, innermost first: a name the
/// library proves the target lacks falls through to the next layer and then to the locals
/// (`with Source do Destination.FocusControl` on two TField parameters); a name the library target has is typed
/// through the library (`with Dest do Collection.BeginUpdate` on a TFieldDef); a project target's member typed by
/// a library type continues through the library (`with F do Lst.Sort` on a TStringList field).</summary>
/// <remarks>One fixture project is written to a scratch folder, indexed with the platform library (read only) and
/// asked, per probe member name, for its stored external target and call edge. RED on the base (X6 + X5): P1-P4.
/// Control C1 (a project member of a project target) is green before and after. Negatives: N1 (the library
/// target HAS the name -- TStrings.Count -- so the outer parameter Count never answers), N2 (a target whose type
/// neither the project nor the library declares keeps the scope undecided). Category v220x7.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be indexed.</summary>
  EX7Setup = class(Exception);

  /// <summary>Receivers inside with blocks over library-typed targets and members.</summary>
  [TestFixture]
  [Category('v220x7')]
  TDLV220X7WithLibrary = class
  strict private
    FWork, FDb, FSetupError: string;
    function Probe(const pName: string): string;
  public
    /// <summary>Writes and indexes the fixture project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A call whose receiver is typed through the with scope binds the library member.</summary>
    /// <param name="pName">The member called.</param>
    /// <param name="pTarget">Its expected external target.</param>
    [Test]
    [TestCase('P1 name the library target lacks falls through', 'FocusControl,Data.DB.TField.FocusControl')]
    [TestCase('P2 member of the library target', 'BeginUpdate,System.Classes.TCollection.BeginUpdate')]
    [TestCase('P3 innermost lacks it, the outer target has it', 'EndUpdate,System.Classes.TCollection.EndUpdate')]
    [TestCase('P4 library-typed member of a project target', 'Sort,System.Classes.TStringList.Sort')]
    procedure LibraryReceiverBinds(const pName, pTarget: string);
    /// <summary>C1 control: a project-typed member of a project target binds the project method.</summary>
    [Test] procedure ProjectMemberStillBinds;
    /// <summary>N1: the library target has Count, so the outer TX7Counter parameter never answers.</summary>
    [Test] procedure LibraryMemberShadowsOuterName;
    /// <summary>N2: a target of an undeclared type keeps the with scope undecided: nothing binds.</summary>
    [Test] procedure UnknownTargetStaysUndecided;
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  PROG = 'X7Fx';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 v220 X7: the platform library DB lives at this fixed machine path; read only
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 5 * MS_PER_MIN;
  MSG_LEN = 900;
  NO_TARGET = '|';
  DPR =
    'program X7Fx;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  X7Cases in ''X7Cases.pas'';'#10 +
    'begin'#10'  RunAll;'#10'end.'#10;
  CASES =
    'unit X7Cases;'#10'interface'#10'uses'#10'  System.SysUtils, System.Classes, Data.DB;'#10 +
    'type'#10 +
    '  TX7Counter = class'#10'  public'#10'    procedure Bump;'#10'  end;'#10 +
    '  TX7Panel = class'#10'  public'#10'    procedure Paint;'#10'  end;'#10 +
    '  TX7Form = class'#10'  public'#10'    Lst: TStringList;'#10'    Box: TX7Panel;'#10'  end;'#10 +
    'procedure RunAll;'#10 +
    'implementation'#10 +
    'procedure TX7Counter.Bump;'#10'begin'#10'end;'#10 +
    'procedure TX7Panel.Paint;'#10'begin'#10'end;'#10 +
    'procedure CopyProps(Source, Destination: TField);'#10'begin'#10'  with Source do'#10 +
    '    Destination.FocusControl;'#10'end;'#10 +
    'procedure DefCase(Dest: TFieldDef);'#10'begin'#10'  with Dest do'#10'    Collection.BeginUpdate;'#10'end;'#10 +
    'procedure NestCase(Def: TFieldDef; Names: TStringList);'#10'begin'#10'  with Def, Names do'#10 +
    '    Collection.EndUpdate;'#10'end;'#10 +
    'procedure FormCase(F: TX7Form);'#10'begin'#10'  with F do'#10'  begin'#10 +
    '    Lst.Sort;'#10'    Box.Paint;'#10'  end;'#10'end;'#10 +
    'procedure ShadowCase(Names: TStringList; Count: TX7Counter);'#10'begin'#10'  with Names do'#10 +
    '    Count.Bump;'#10'end;'#10 +
    'procedure UnknownCase(Thing: TX7Missing; Other: TField);'#10'begin'#10'  with Thing do'#10 +
    '    Other.Clear;'#10'end;'#10 +
    'procedure RunAll;'#10'begin'#10'end;'#10'end.'#10;

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

procedure TDLV220X7WithLibrary.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v220x7');
  try
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, PROG + '.dpr'), DPR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'X7Cases.pas'), CASES);
    FDb:= TPath.Combine(FWork, 'x7.sqlite');
    var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(FWork, PROG + '.dpr'), '--db', FDb,
      '--library-db', LIBRARY_DB]);
    if not TFile.Exists(FDb) then
      raise EX7Setup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v220 X7: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV220X7WithLibrary.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ '<external target>|<qualified name of the call edge target>' of the call or member access named pName; the
  resolved row wins when the name has several refs (MAX: '|' sorts before any text) }
function TDLV220X7WithLibrary.Probe(const pName: string): string;
begin
  var Sql: string:= 'SELECT MAX(COALESCE(r.external_target, '''') || ''|'' || COALESCE(s.qualified_name, '''')) ' +
    'FROM refs r LEFT JOIN call_edges e ON e.ref_id = r.id LEFT JOIN symbols s ON s.id = e.target_symbol_id ' +
    'WHERE r.name_text = ''' + pName + ''' AND r.kind IN (''call'', ''member-access'')';
  var Run: TDLProcResult:= Engine(['sql', '--query', Sql, '--db', FDb, '--json']);
  var M: TMatch:= TRegEx.Match(Run.StdOut, '"rows"\s*:\s*\[\s*\[\s*"([^"]*)"');
  if not M.Success then
    raise EX7Setup.Create('sql gave no row for ' + pName + ': ' + Copy(Run.Both, 1, MSG_LEN));
  Result:= M.Groups[1].Value;
end;

procedure TDLV220X7WithLibrary.LibraryReceiverBinds(const pName, pTarget: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(pTarget + NO_TARGET, Probe(pName), pName);
end;

procedure TDLV220X7WithLibrary.ProjectMemberStillBinds;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(NO_TARGET + 'X7Cases.TX7Panel.Paint', Probe('Paint'));
end;

procedure TDLV220X7WithLibrary.LibraryMemberShadowsOuterName;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.IsFalse(Probe('Bump').EndsWith('X7Cases.TX7Counter.Bump'), 'Bump=' + Probe('Bump'));
end;

procedure TDLV220X7WithLibrary.UnknownTargetStaysUndecided;
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(NO_TARGET, Probe('Clear'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220X7WithLibrary);

end.
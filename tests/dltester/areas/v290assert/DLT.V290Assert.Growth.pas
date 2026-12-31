unit DLT.V290Assert.Growth;

/// <summary>2.10: work that grew with the square or the cube of the size of one unit ends in time.</summary>
/// <remarks>Category v290assert. Before, on an idle machine: the chain of literals took more than ten minutes to index, the unit
/// with many variables several minutes to lint.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Process,
  DLT.T2c4.Common;

type
  /// <summary>One long chain of literals, one unit with many variables.</summary>
  [TestFixture]
  [Category('v290assert')]
  TDLV290AssertGrowthTest = class
  private
    FFx: TC4Fx;
    function RunWithFault(const AFault: string; const AMore: TArray<string>): TDLProcResult;
    { Runs AArgs and, as the reference load, a fresh index of AFolder; fails when AArgs needs more than ALine times the
      processor time of the index run. Seconds alone say nothing: they change with the core and the load. }
    function RunInStep(const AArgs: TArray<string>; const AFolder: string; ALine: Double): TDLProcResult;
    procedure RunRule(const AFolder, ARule: string; AHits: Integer; ALine: Double);
  public
    [SetupFixture] procedure SetupFixture;
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>1900 literals in one expression: indexed in time, and every literal keeps its kind.</summary>
    [Test] procedure Index_LongLiteralChain_Ends;
    /// <summary>The kind of a literal is that of the nearest section: resourcestring, const, or by its text.</summary>
    [Test] procedure Index_LiteralKinds_AreThoseOfTheSection;
    /// <summary>4000 variables that 4000 routines write: one finding each, in time.</summary>
    [Test] procedure Lint_ManyGlobalVariables_Ends;
    /// <summary>8000 methods without a comment in one unit: one finding each, an override none, in time.</summary>
    [Test] procedure Lint_ManyUndocumentedMethods_Ends;
    /// <summary>1200 branches of else if: linted in time.</summary>
    [Test] procedure Lint_LongElseIfChain_Ends;
    /// <summary>A literal of 200 KB, as a damaged file can have it: the rule that looks for decryption ends and still finds the read.</summary>
    [Test] procedure Lint_HugeLiteral_Ends;
    /// <summary>Two rules that fill the stack cost their own findings, not the report. Only on an engine without EurekaLog, as it is
    /// released: the call tracer of a -NoStage build ends the process on the full stack, there the test reports itself as not checked.</summary>
    [Test] procedure LintAll_StackOverflowInRules_KeepsTheReport;
    /// <summary>2.15: the same with the small frames of a real rule, thousands of them. Only on the 64-bit engine: Windows takes minutes to unwind them in
    /// a large 32-bit program.</summary>
    [Test] procedure LintAll_StackOverflowOfSmallFrames_KeepsTheReport;
    /// <summary>2.15: the guard page cannot be set again: the run is done again without the rule on that file, and the report says so.</summary>
    [Test] procedure LintAll_StackThatStaysDamaged_KeepsTheReport;
    /// <summary>2.15: the only rule of the run fills the stack: no finding, but the exit code is 2 and not 0.</summary>
    [Test] procedure LintAll_OnlyRuleFillsTheStack_IsNotClean;
    /// <summary>With --jobs: a file that ends every process that reads it is named, the others are reported, the summary counts it as not read.</summary>
    [Test] procedure LintAll_FileThatEndsAProcess_KeepsTheReport;
    /// <summary>An .inc of C++ is named and left out by a folder walk; a Delphi .inc that opens with a line of stars stays.</summary>
    [Test] procedure Index_CppInclude_IsLeftOut;
    /// <summary>packed set of T: the unit is read whole, and the routine after it has its row at its line.</summary>
    [Test] procedure Index_PackedSet_IsRead;
    /// <summary>A unit that is finished by its include (implementation and end. are there): the unit has its symbols, the include its own.</summary>
    [Test] procedure Index_UnitFinishedByItsInclude_IsRead;
    /// <summary>200 anonymous methods inside each other: linted in time, and the empty range in the innermost one is found.</summary>
    [Test] procedure Lint_NestedAnonymousMethods_Ends;
    /// <summary>150 classes ten levels below one with 300 virtual methods, each constructor calls one of them.</summary>
    [Test] procedure LintAll_ManyConstructorsDeepClasses_Ends;
    /// <summary>One unit with 2500 interfaces of one class each, like an import unit.</summary>
    [Test] procedure LintAll_ManyInterfacesInOneUnit_Ends;
    /// <summary>600 public methods used in their own class only; another unit names them in 18000 inactive lines, all but one,
    /// and that one only inside a longer word: the rule reports the one.</summary>
    [Test] procedure LintAll_ManyNamesInInactiveCode_Ends;
    /// <summary>400 classes show a dialog in an overridden method, and a chain of 400 calls leads from a console program
    /// to the method of the base class: one finding, at the call in the program.</summary>
    [Test] procedure LintAll_ManyOverridesLongCallChain_Ends;
    /// <summary>A service method shows a dialog itself, and the dialog routine is in the index and shows one too:
    /// one finding for the line, not a second one for the way through that routine.</summary>
    [Test] procedure LintAll_ServiceMethodShowsDialog_ReportedOnce;
    /// <summary>A program file with a control character in a path and a unit pair that shares 700 constants:
    /// no rule fails; the switch and the leak report are found below ANSI letters as they are in plain text.</summary>
    [Test] procedure LintAll_OddFiles_NoRuleIsLost;
    /// <summary>A .pas that is a search result, not a unit: its uses clause holds no file name, and no rule fails on it.</summary>
    [Test] procedure Lint_DamagedUsesClause_NoRuleFails;
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Math,
  DLT.T3s1.Common;

const
  RUN_MS    = 900000; { wall time, only against a run that never ends: on a full machine a process gets a tenth of a core }
  LITERALS  = 1900;
  VARIABLES = 4000;
  METHODS   = 8000;
  BRANCHES  = 1200;
  LETTERS   = 200000;
  INNER     = 200;
  VIRTUALS  = 300;
  LEAVES    = 150;
  STEPS  = 600; { methods of the class in inactive\ }
  ROUNDS = 30; { times each is named in inactive code }
  KIDS   = 400; { classes, and calls in a row, in reach\ }
  HEIRS     = 2500;
  SHARED    = 700;    { constants of one unit, their names together longer than 32767 characters }
  GROWTH_RUNS = 3; { a run on a slow core of a full machine needs up to three times as long: the smallest of three counts }
  { How much longer than the index run of the same source a rule may take. Measured: the engine after / before the repair. }
  LINE_DOCS     = 0.25; { 0.03 / 2.3 }
  LINE_CHAINIF  = 6.0;  { 2.1 / 40 to 71 }
  LINE_HUGE     = 6.0;  { 0.6 / over 1000 }
  LINE_INNER    = 16.0; { 1.6 / 169 }
  LINE_DEEPC    = 12.0; { 1.3 / 138 }
  LINE_HEIRS    = 3.5;  { 0.8 / about 14 }
  LINE_INACTIVE = 9.0;  { 0.4 / about 200 }
  LINE_REACH    = 10.0; { 1.0 / about 107 }
  LINE_NONE     = 1000.0; { the case is not about time }
  LF        = #10;
  FAULT_ENV = 'DRAGLINT_TEST_FAULT';
  CRASH_ENV = 'DRAGLINT_TEST_LINT_SCAN_FAULT';

function Repeated(const pText: string; pCount: Integer): string;
begin
  var Text: TStringBuilder:= TStringBuilder.Create;
  try
    for var I: Integer:= 1 to pCount do Text.Append(pText.Replace('%d', I.ToString));
    Result:= Text.ToString;
  finally
    Text.Free;
  end;
end;

procedure TDLV290AssertGrowthTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v290growth');
  FFx.Put('chain\Chain.pas', 'unit Chain;' + LF + LF + 'interface' + LF + LF + 'function Work(const pA: string): string;' + LF + LF +
    'implementation' + LF + LF + 'function Work(const pA: string): string;' + LF + 'begin' + LF + '  Result := pA' +
    Repeated(LF + '    + ''part%d'' + pA', LITERALS) + ';' + LF + 'end;' + LF + LF + 'end.' + LF);
  FFx.Put('kinds\Kinds.pas', 'unit Kinds;' + LF + LF + 'interface' + LF + LF + 'resourcestring' + LF + '  R = ''kindres %s'';' + LF + 'const' + LF +
    '  C = ''kindconst %s'';' + LF + LF + 'implementation' + LF + LF + 'procedure Work;' + LF + 'const' + LF + '  L = ''kindlocal'';' + LF + 'begin' + LF +
    '  Writeln(''kindformat %s'');' + LF + '  Writeln(''kindplain'');' + LF + 'end;' + LF + LF + 'end.' + LF);
  FFx.Put('vars\Vars.pas', 'unit Vars;' + LF + LF + 'interface' + LF + LF + 'var' + LF + Repeated('  G%d: Integer;' + LF, VARIABLES) + LF +
    'implementation' + LF + LF + Repeated('procedure P%d;' + LF + 'begin' + LF + '  G%d := 1;' + LF + 'end;' + LF + LF, VARIABLES) + 'end.' + LF);
  FFx.Put('docs\Docs.pas', 'unit Docs;' + LF + LF + 'interface' + LF + LF + 'type' + LF + '  TBig = class' + LF + '  public' + LF +
    '    procedure AfterConstruction; override;' + LF + Repeated('    procedure Work%d(pA: Integer);' + LF, METHODS) + '  end;' + LF + LF +
    'implementation' + LF + LF + 'procedure TBig.AfterConstruction;' + LF + 'begin' + LF + '  inherited;' + LF + 'end;' + LF + LF +
    Repeated('procedure TBig.Work%d(pA: Integer);' + LF + 'begin' + LF + '  Writeln(pA);' + LF + 'end;' + LF + LF, METHODS) + 'end.' + LF);
  FFx.Put('chainif\ChainIf.pas', 'unit ChainIf;' + LF + LF + 'interface' + LF + LF + 'procedure Work(pA: Integer);' + LF + LF +
    'implementation' + LF + LF + 'procedure Work(pA: Integer);' + LF + 'begin' + LF + '  if pA = 0 then Writeln(''0'')' +
    Repeated(LF + '  else if pA = %d then Writeln(''%d'')', BRANCHES) + ';' + LF + 'end;' + LF + LF + 'end.' + LF);
  FFx.Put('huge\Huge.pas', 'unit Huge;' + LF + LF + 'interface' + LF + LF + 'uses' + LF + '  System.IniFiles;' + LF + LF + 'function Work(const pIni: TIniFile): string;' +
    LF + LF + 'implementation' + LF + LF + 'function Work(const pIni: TIniFile): string;' + LF + 'begin' + LF + '  Writeln(''' + StringOfChar('a', LETTERS) + ''');' +
    LF + '  Result := pIni.ReadString(''Db'', ''Password'', '''');' + LF + 'end;' + LF + LF + 'end.' + LF);
  FFx.Put('cpp\Good.pas', 'unit Good;' + LF + LF + 'interface' + LF + LF + '{$I Stars.inc}' + LF + LF + 'procedure Work;' + LF + LF +
    'implementation' + LF + LF + 'procedure Work;' + LF + 'begin' + LF + '  try' + LF + '    Writeln(1);' + LF + '  except' + LF + '  end;' + LF +
    'end;' + LF + LF + 'end.' + LF);
  FFx.Put('found\Found.pas', 'File DRVR.PAS ...>:' + LF + '7         Forms, Dialogs, StdCtrls;' + LF + 'File A.PAS ...>:' + LF + '5       Uses DBTables, Forms, Basics;' + LF +
    'File B.PAS ...>:' + LF + '9    Basics, Plan, AccPlans;' + LF);
  FFx.Put('inner\Inner.pas', 'unit Inner;' + LF + LF + 'interface' + LF + LF + 'uses' + LF + '  System.Classes;' + LF + LF + 'implementation' + LF + LF + 'procedure Work;' + LF +
    'var' + LF + '  A: Integer;' + LF + 'begin' + LF + '  A := 1;' + LF + Repeated('TThread.Queue(nil, procedure begin' + LF, INNER) + 'if (A > 5) and (A < 3) then Exit;' + LF +
    Repeated('end);' + LF, INNER) + 'end;' + LF + LF + 'end.' + LF);
  for var Name: string in ['Ansi', 'Plain'] do
  begin
    var Remark: string:= '{ ' + StringOfChar(if Name = 'Ansi' then Char($E9) else 'e', 300) + ' }';
    FFx.Put('odd\' + Name + '.pas', '');
    TFile.WriteAllText(FFx.P('odd\' + Name + '.pas'), 'unit ' + Name + ';' + LF + LF + 'interface' + LF + LF + 'procedure One;' + LF + 'procedure Two;' + LF + LF +
      'implementation' + LF + LF + Remark + LF + LF + 'procedure One;' + LF + 'begin' + LF + 'end;' + LF + LF + '{$B+}' + LF + 'procedure Two;' + LF +
      'begin' + LF + 'end;' + LF + LF + 'end.' + LF, TEncoding.ANSI);
    FFx.Put('odd\' + Name + 'Prog.dpr', '');
    TFile.WriteAllText(FFx.P('odd\' + Name + 'Prog.dpr'), 'program ' + Name + 'Prog;' + LF + LF + Remark + LF + LF + 'begin' + LF +
      '  ReportMemoryLeaksOnShutdown := True;' + LF + 'end.' + LF, TEncoding.ANSI);
  end;
  FFx.Put('odd\Broken.dpr', 'program Broken;' + LF + LF + 'uses' + LF + '  Forms,' + LF + '  Bad in ''BAD'#1'PAS'' {BadForm};' + LF + LF + 'begin' + LF + 'end.' + LF);
  FFx.Put('odd\Many.pas', 'unit Many;' + LF + LF + 'interface' + LF + LF + 'const' + LF +
    Repeated('  AQuiteLongNameOfOneConstantInTheUnitManyNumber%d = 1;' + LF, SHARED) + LF + 'implementation' + LF + LF + 'end.' + LF);
  FFx.Put('odd\Reader.pas', 'unit Reader;' + LF + LF + 'interface' + LF + LF + 'uses' + LF + '  Many;' + LF + LF + 'function Sum: Integer;' + LF + LF +
    'implementation' + LF + LF + 'function Sum: Integer;' + LF + 'begin' + LF + '  Result := 0;' + LF +
    Repeated('  Inc(Result, AQuiteLongNameOfOneConstantInTheUnitManyNumber%d);' + LF, SHARED) + 'end;' + LF + LF + 'end.' + LF);
  var Levels: string:= '';
  for var I: Integer:= 1 to 10 do Levels:= Levels + Format('  T%d = class(T%d)' + LF + '    procedure W%d; virtual;' + LF + '  end;' + LF, [I, I - 1, I]);
  FFx.Put('deepc\Deep.pas', 'unit Deep;' + LF + LF + 'interface' + LF + LF + 'type' + LF + '  T0 = class' + LF + Repeated('    procedure V%d; virtual;' + LF, VIRTUALS) +
    '  end;' + LF + Levels + LF + 'implementation' + LF + LF + Repeated('procedure T0.V%d;' + LF + 'begin' + LF + 'end;' + LF + LF, VIRTUALS) + 'end.' + LF);
  FFx.Put('deepc\Leaves.pas', 'unit Leaves;' + LF + LF + 'interface' + LF + LF + 'uses' + LF + '  Deep;' + LF + LF + 'type' + LF +
    Repeated('  TLast%d = class(T10)' + LF + '    constructor Create;' + LF + '  end;' + LF, LEAVES) + LF + 'implementation' + LF + LF +
    Repeated('constructor TLast%d.Create;' + LF + 'begin' + LF + '  inherited Create;' + LF + '  V7;' + LF + 'end;' + LF + LF, LEAVES) + 'end.' + LF);
  FFx.Put('inactive\Own.pas', 'unit Own;' + LF + LF + 'interface' + LF + LF + 'type' + LF + '  TOwn = class' + LF + '  public' + LF +
    Repeated('    procedure Step%dX;' + LF, STEPS) + '    procedure Lonely;' + LF + '  end;' + LF + LF + 'implementation' + LF + LF +
    Repeated('procedure TOwn.Step%dX;' + LF + 'begin' + LF + '  Lonely;' + LF + 'end;' + LF + LF, STEPS) +
    'procedure TOwn.Lonely;' + LF + 'begin' + LF + Repeated('  Step%dX;' + LF, STEPS) + 'end;' + LF + LF + 'end.' + LF);
  FFx.Put('inactive\Other.pas', 'unit Other;' + LF + LF + 'interface' + LF + LF + 'implementation' + LF + LF + '{$IFDEF NEVER_DEFINED}' + LF +
    'procedure Old;' + LF + 'begin' + LF + '  NotLonely;' + LF + Repeated(Repeated('  Own.STEP%dX;' + LF, STEPS), ROUNDS) + 'end;' + LF +
    '{$ENDIF}' + LF + LF + 'end.' + LF);
  var Chain: string:= '';
  for var I: Integer:= 1 to KIDS do
    Chain:= Chain + 'procedure Go' + I.ToString + '(pItem: TBase);' + LF + 'begin' + LF + '  Go' + (I - 1).ToString + '(pItem);' + LF + 'end;' + LF + LF;
  FFx.Put('reach\Kids.pas', 'unit Kids;' + LF + LF + 'interface' + LF + LF + 'uses' + LF + '  Vcl.Dialogs;' + LF + LF + 'type' + LF +
    '  TBase = class' + LF + '    procedure Run; virtual;' + LF + '  end;' + LF +
    Repeated('  TKid%d = class(TBase)' + LF + '    procedure Run; override;' + LF + '  end;' + LF, KIDS) + LF +
    'procedure Go' + KIDS.ToString + '(pItem: TBase);' + LF + LF + 'implementation' + LF + LF + 'procedure TBase.Run;' + LF + 'begin' + LF + 'end;' + LF + LF +
    Repeated('procedure TKid%d.Run;' + LF + 'begin' + LF + '  ShowMessage(''x'');' + LF + 'end;' + LF + LF, KIDS) +
    'procedure Go0(pItem: TBase);' + LF + 'begin' + LF + '  pItem.Run;' + LF + 'end;' + LF + LF + Chain + 'end.' + LF);
  FFx.Put('reach\Con.dpr', 'program Con;' + LF + LF + '{$APPTYPE CONSOLE}' + LF + LF + 'uses' + LF + '  Kids in ''Kids.pas'';' + LF + LF +
    'begin' + LF + '  Go' + KIDS.ToString + '(TKid1.Create);' + LF + 'end.' + LF);
  FFx.Put('svc\Dialogs.pas', 'unit Dialogs;' + LF + LF + 'interface' + LF + LF + 'procedure ShowMessage(const pText: string);' + LF + LF +
    'implementation' + LF + LF + 'uses' + LF + '  Winapi.Windows;' + LF + LF + 'procedure ShowMessage(const pText: string);' + LF + 'begin' + LF +
    '  MessageBox(0, PChar(pText), '''', 0);' + LF + 'end;' + LF + LF + 'end.' + LF);
  FFx.Put('svc\Work.pas', 'unit Work;' + LF + LF + 'interface' + LF + LF + 'uses' + LF + '  SvcMgr, Dialogs;' + LF + LF + 'type' + LF +
    '  TWorker = class(TService)' + LF + '    procedure ServiceExecute(Sender: TService);' + LF + '  end;' + LF + LF + 'implementation' + LF + LF +
    'procedure TWorker.ServiceExecute(Sender: TService);' + LF + 'begin' + LF + '  ShowMessage(''connection lost'');' + LF + 'end;' + LF + LF + 'end.' + LF);
  FFx.Put('heirs\Heirs.pas', 'unit Heirs;' + LF + LF + 'interface' + LF + LF + 'type' + LF +
    Repeated('  IOne%d = interface' + LF + '    procedure Work;' + LF + '  end;' + LF + '  TOne%d = class(TInterfacedObject, IOne%d)' + LF +
      '    procedure Work;' + LF + '  end;' + LF, HEIRS) + LF + 'implementation' + LF + LF +
    Repeated('procedure TOne%d.Work;' + LF + 'begin' + LF + 'end;' + LF + LF, HEIRS) + 'end.' + LF);
  FFx.Put('packed\Packed.pas', 'unit Packed;' + LF + LF + 'interface' + LF + LF + 'type' + LF + '  TId = (idA, idB);' + LF + '  TIds = packed set of TId;' + LF + LF +
    'procedure AfterIt(pA: TIds);' + LF + LF + 'implementation' + LF + LF + 'procedure AfterIt(pA: TIds);' + LF + 'begin' + LF + 'end;' + LF + LF + 'end.' + LF);
  FFx.Put('forms\TailUnit.pas', 'unit TailUnit;' + LF + LF + 'interface' + LF + LF + 'uses' + LF + '  System.SysUtils;' + LF + LF + 'procedure InHost;' + LF + LF +
    '{$I Tail.inc}' + LF);
  FFx.Put('forms\Tail.inc', 'procedure InTail;' + LF + LF + 'implementation' + LF + LF + 'procedure InHost;' + LF + 'begin' + LF + 'end;' + LF + LF +
    'procedure InTail;' + LF + 'begin' + LF + 'end;' + LF + LF + 'end.' + LF);
  FFx.Put('cpp\Good2.pas', 'unit Good2;' + LF + LF + 'interface' + LF + LF + 'procedure Work2;' + LF + LF + 'implementation' + LF + LF +
    'procedure Work2;' + LF + 'begin' + LF + 'end;' + LF + LF + 'end.' + LF);
  FFx.Put('cpp\Stars.inc', '//*************' + LF + '// options' + LF + '{$DEFINE STARS}' + LF);
  FFx.Put('cpp\Ops.h.inc', '// generated' + LF + '#ifdef GET_OPS' + LF + 'namespace a { class B; }' + LF + '#endif' + LF);
  FFx.Put('cpp\Types.inc', '/* Autogenerated; don''t edit */' + LF + 'class C;' + LF);
end;

procedure TDLV290AssertGrowthTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

procedure TDLV290AssertGrowthTest.Index_LongLiteralChain_Ends;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('chain'), '--db', FFx.P('chain.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdErr);
  var Asked: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--db', FFx.P('chain.sqlite'), '--json', '--query',
    'select count(*) from string_literals where kind = ''literal'''], FFx.Work, RUN_MS);
  Assert.Contains(Asked.StdOut, LITERALS.ToString, Asked.StdOut + Asked.StdErr);
end;

procedure TDLV290AssertGrowthTest.Index_LiteralKinds_AreThoseOfTheSection;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('kinds'), '--db', FFx.P('kinds.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdErr);
  var Asked: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--db', FFx.P('kinds.sqlite'), '--json', '--query',
    'select group_concat(kind || ''='' || text, '';'') from (select kind, text from string_literals where text like ''kind%'' order by start_line)'], FFx.Work, RUN_MS);
  Assert.Contains(Asked.StdOut, 'resourcestring=kindres %s;const=kindconst %s;const=kindlocal;format=kindformat %s;literal=kindplain', Asked.StdOut + Asked.StdErr);
end;

procedure TDLV290AssertGrowthTest.Lint_ManyGlobalVariables_Ends;
begin
  var Made: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('vars'), '--db', FFx.P('vars.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Made.ExitCode, Made.StdErr);
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint-all', '--db', FFx.P('vars.sqlite'), '--library-db', 'none', '--no-reindex', '--quiet',
    '--rule', 'mutable-global-variable'], FFx.Work, RUN_MS);
  Assert.Contains(Ran.StdOut, 'G4000', Ran.StdErr);
  Assert.Contains(Ran.StdOut, 'Only P4000 writes it');
end;

procedure TDLV290AssertGrowthTest.Lint_ManyUndocumentedMethods_Ends;
begin
  var Made: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('docs'), '--db', FFx.P('docs.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Made.ExitCode, Made.StdErr);
  var Ran: TDLProcResult:= RunInStep(['lint-all', '--db', FFx.P('docs.sqlite'), '--library-db', 'none', '--no-reindex', '--quiet',
    '--rule', 'missing-doc'], 'docs', LINE_DOCS);
  Assert.Contains(Ran.StdOut, 'Work8000', Ran.StdErr);
  Assert.DoesNotContain(Ran.StdOut, 'AfterConstruction');
end;

procedure TDLV290AssertGrowthTest.Lint_LongElseIfChain_Ends;
begin
  var Made: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('chainif'), '--db', FFx.P('chainif.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Made.ExitCode, Made.StdErr);
  var Ran: TDLProcResult:= RunInStep(['lint-all', '--db', FFx.P('chainif.sqlite'), '--library-db', 'none', '--no-reindex', '--quiet',
    '--rule', 'prefer-case'], 'chainif', LINE_CHAINIF);
  Assert.Contains(Ran.StdOut, 'prefer-case', Ran.StdErr);
end;

procedure TDLV290AssertGrowthTest.Lint_HugeLiteral_Ends;
begin
  var Ran: TDLProcResult:= RunInStep(['lint', FFx.P('huge\Huge.pas'), '--rule', 'secret-read-not-decrypted', '--enable',
    'secret-read-not-decrypted'], 'huge', LINE_HUGE);
  Assert.Contains(Ran.StdOut, 'secret-read-not-decrypted', Ran.StdErr);
end;

procedure TDLV290AssertGrowthTest.Index_CppInclude_IsLeftOut;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('cpp'), '--db', FFx.P('cpp.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdErr);
  Assert.Contains(Ran.StdOut, 'Ops.h.inc: C / C++ source, not Delphi');
  Assert.Contains(Ran.StdOut, 'Types.inc: C / C++ source, not Delphi');
  var Asked: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--db', FFx.P('cpp.sqlite'), '--json', '--query', 'select path from files'], FFx.Work, RUN_MS);
  Assert.Contains(Asked.StdOut, 'Stars.inc', Asked.StdErr);
  Assert.DoesNotContain(Asked.StdOut, 'Ops.h.inc');
  Assert.DoesNotContain(Asked.StdOut, 'Types.inc');
end;

function HasEurekaLog(const pExe: string): Boolean;
begin
  Result:= TEncoding.ANSI.GetString(TFile.ReadAllBytes(pExe)).Contains('TEurekaStackListV7');
end;

const
  NOT_CHECKED = 'SKIP: not checked, this engine carries EurekaLog (build with DL_ENGINE_EL=0)';
  OTHER_RULE  = 'try-except-swallowed';
  LANE_RULE   = 'foreign-form-control-access';
  GATE_RULE   = 'enum-raw-literal';

{ lint-all over the folder cpp while AFault is planted. }
function TDLV290AssertGrowthTest.RunWithFault(const AFault: string; const AMore: TArray<string>): TDLProcResult;
begin
  var Made: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('cpp'), '--db', FFx.P('fault.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Made.ExitCode, Made.StdErr);
  SetEnvironmentVariable(FAULT_ENV, PChar(AFault));
  try
    var Args: TArray<string>:= ['lint-all', '--db', FFx.P('fault.sqlite'), '--library-db', 'none', '--no-reindex', '--quiet'];
    Result:= TDLProcess.Run(TT3.Exe, Args + AMore, FFx.Work, RUN_MS);
  finally
    SetEnvironmentVariable(FAULT_ENV, nil);
  end;
  Assert.DoesNotContain(Result.StdErr, 'FATAL');
  Assert.AreNotEqual(0, Result.ExitCode, 'an incomplete run is not clean');
end;

{ The report is there, and it names both rules and the file. }
procedure CheckReport(const ARan: TDLProcResult);
begin
  Assert.Contains(ARan.StdOut, OTHER_RULE, ARan.StdErr);
  Assert.Contains(ARan.StdOut, 'incomplete: 2 rule(s) failed');
  for var Rule: string in [GATE_RULE, LANE_RULE] do
    Assert.Contains(ARan.StdErr, 'rule ' + Rule + ': skipped for Good2.pas (EStackOverflow');
end;

procedure TDLV290AssertGrowthTest.LintAll_StackOverflowInRules_KeepsTheReport;
begin
  if HasEurekaLog(TT3.Exe) then Assert.Pass(NOT_CHECKED);
  CheckReport(RunWithFault(Format('%s/EStackOverflow,%s/EStackOverflow', [GATE_RULE, LANE_RULE]), ['--enable', GATE_RULE + ',' + LANE_RULE]));
end;

procedure TDLV290AssertGrowthTest.LintAll_StackOverflowOfSmallFrames_KeepsTheReport;
begin
  if HasEurekaLog(TT3.Exe) then Assert.Pass(NOT_CHECKED);
  var Binary: DWORD;
  if GetBinaryType(PChar(TT3.Exe), Binary) and (Binary = SCS_32BIT_BINARY) then Assert.Pass('SKIP: not checked, Windows needs minutes for it in the 32-bit engine');
  CheckReport(RunWithFault(Format('%s/EStackOverflow.Small,%s/EStackOverflow.Small', [GATE_RULE, LANE_RULE]), ['--enable', GATE_RULE + ',' + LANE_RULE]));
end;

procedure TDLV290AssertGrowthTest.LintAll_StackThatStaysDamaged_KeepsTheReport;
begin
  if HasEurekaLog(TT3.Exe) then Assert.Pass(NOT_CHECKED);
  var Ran: TDLProcResult:= RunWithFault(LANE_RULE + '/EStackOverflow.Lost', ['--enable', LANE_RULE]);
  Assert.Contains(Ran.StdErr, 'The run starts again without it there');
  Assert.Contains(Ran.StdErr, 'had used up the stack');
  Assert.Contains(Ran.StdOut, OTHER_RULE, Ran.StdErr);
  Assert.Contains(Ran.StdOut, 'incomplete: ');
  Assert.Contains(Ran.StdOut, 'Good2.pas');
end;

procedure TDLV290AssertGrowthTest.LintAll_OnlyRuleFillsTheStack_IsNotClean;
const
  EXIT_NOT_ANSWERED = 2;
begin
  if HasEurekaLog(TT3.Exe) then Assert.Pass(NOT_CHECKED);
  var Ran: TDLProcResult:= RunWithFault(GATE_RULE + '/EStackOverflow', ['--rule', GATE_RULE]);
  Assert.AreEqual(EXIT_NOT_ANSWERED, Ran.ExitCode, Ran.StdErr);
end;

procedure TDLV290AssertGrowthTest.LintAll_FileThatEndsAProcess_KeepsTheReport;
begin
  var Made: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('cpp'), '--db', FFx.P('crash.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Made.ExitCode, Made.StdErr);
  var Ran: TDLProcResult;
  SetEnvironmentVariable(CRASH_ENV, 'file/Good2.pas');
  try
    Ran:= TDLProcess.Run(TT3.Exe, ['lint-all', '--db', FFx.P('crash.sqlite'), '--library-db', 'none', '--no-reindex', '--quiet', '--jobs', '2'], FFx.Work, RUN_MS);
  finally
    SetEnvironmentVariable(CRASH_ENV, nil);
  end;
  Assert.Contains(Ran.StdOut, 'try-except-swallowed', Ran.Both);
  Assert.Contains(Ran.Both, 'exit code C00000FD', Ran.Both);
  Assert.Contains(Ran.Both, 'Good2.pas');
  Assert.Contains(Ran.Both, '1 file(s) not read');
end;

procedure TDLV290AssertGrowthTest.Index_PackedSet_IsRead;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('packed'), '--db', FFx.P('packed.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdErr);
  Assert.DoesNotContain(Ran.StdOut, 'parse error', Ran.StdOut);
  var Asked: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--db', FFx.P('packed.sqlite'), '--json', '--query',
    'select group_concat(x, '';'') from (select s.name || ''='' || s.kind || ''@'' || s.start_line || ''.'' || s.start_col as x from symbols s join files f on f.id = s.file_id ' +
    'where f.path like ''%Packed.pas'' and s.name in (''TIds'', ''AfterIt'') order by s.start_line, s.name)'], FFx.Work, RUN_MS);
  Assert.Contains(Asked.StdOut, 'TIds=', Asked.StdOut + Asked.StdErr);
  Assert.Contains(Asked.StdOut, '@7.3', Asked.StdOut);
  Assert.Contains(Asked.StdOut, 'AfterIt=');
end;

procedure TDLV290AssertGrowthTest.Index_UnitFinishedByItsInclude_IsRead;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('forms'), '--db', FFx.P('tail.sqlite'), '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.StdErr);
  var Asked: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['sql', '--db', FFx.P('tail.sqlite'), '--json', '--query',
    'select group_concat(x, '';'') from (select replace(f.path, rtrim(f.path, replace(f.path, ''\'', '''')), '''') || ''='' || s.name || ''/'' || s.kind as x ' +
    'from symbols s join files f on f.id = s.file_id where f.path like ''%Tail%'' order by f.path, s.start_line)'], FFx.Work, RUN_MS);
  Assert.Contains(Asked.StdOut, 'TailUnit.pas=TailUnit/', Asked.StdOut + Asked.StdErr);
  Assert.Contains(Asked.StdOut, 'TailUnit.pas=InHost/', Asked.StdOut);
  Assert.Contains(Asked.StdOut, 'Tail.inc=InTail/', Asked.StdOut);
end;

procedure TDLV290AssertGrowthTest.Lint_NestedAnonymousMethods_Ends;
begin
  var Ran: TDLProcResult:= RunInStep(['lint', FFx.P('inner\Inner.pas'), '--rule', 'contradictory-condition'], 'inner', LINE_INNER);
  Assert.Contains(Ran.StdOut, 'contradictory-condition: ', Ran.Both);
end;

function TDLV290AssertGrowthTest.RunInStep(const AArgs: TArray<string>; const AFolder: string; ALine: Double): TDLProcResult;
begin
  Result:= Default(TDLProcResult);
  var Rule: Int64:= High(Int64);
  var Load: Int64:= High(Int64);
  for var I: Integer:= 1 to GROWTH_RUNS do
  begin
    Result:= TDLProcess.Run(TT3.Exe, ['index', FFx.P(AFolder), '--db', FFx.Work + '\' + AFolder + '.ref' + I.ToString + '.sqlite',
      '--library-db', 'none'], FFx.Work, RUN_MS);
    Assert.AreEqual(0, Result.ExitCode, Result.Both);
    Load:= Min(Load, Int64(Result.CpuMs));
    Result:= TDLProcess.Run(TT3.Exe, AArgs, FFx.Work, RUN_MS);
    Rule:= Min(Rule, Int64(Result.CpuMs));
    if Rule <= ALine * Load then Exit;
  end;
  Assert.Fail(Format('the rule took %d ms of processor time, the index run %d ms: %.1f times, the line is %.1f', [Rule, Load, Rule / Load, ALine]));
end;

{ Indexes the folder and runs one rule over it; fails when it needs too much processor time. }
procedure TDLV290AssertGrowthTest.RunRule(const AFolder, ARule: string; AHits: Integer; ALine: Double);
begin
  var Db: string:= FFx.Work + '\' + AFolder + '.sqlite';
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P(AFolder), '--db', Db, '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
  Ran:= RunInStep(['lint-all', '--db', Db, '--library-db', 'none', '--no-reindex', '--no-budget', '--jobs', '1', '--rule', ARule,
    '--output', FFx.Work + '\' + AFolder + '.txt'], AFolder, ALine);
  { 2.11: the text report prints the same words once per file, the total counts every finding }
  Assert.Contains(Ran.Both, Format('lint-all: %d finding(s)', [AHits]));
end;

procedure TDLV290AssertGrowthTest.LintAll_ManyConstructorsDeepClasses_Ends;
begin
  RunRule('deepc', 'virtual-method-in-constructor', LEAVES, LINE_DEEPC);
end;

procedure TDLV290AssertGrowthTest.LintAll_ManyInterfacesInOneUnit_Ends;
begin
  RunRule('heirs', 'speculative-generality', HEIRS, LINE_HEIRS);
end;

procedure TDLV290AssertGrowthTest.LintAll_ManyNamesInInactiveCode_Ends;
begin
  RunRule('inactive', 'member-could-be-private', 1, LINE_INACTIVE);
end;

procedure TDLV290AssertGrowthTest.LintAll_ManyOverridesLongCallChain_Ends;
begin
  RunRule('reach', 'ui-call-in-console-or-service', 1, LINE_REACH);
end;

procedure TDLV290AssertGrowthTest.LintAll_ServiceMethodShowsDialog_ReportedOnce;
begin
  RunRule('svc', 'ui-call-in-console-or-service', 1, LINE_NONE);
end;

procedure TDLV290AssertGrowthTest.LintAll_OddFiles_NoRuleIsLost;
const
  RULES = 'uses-global-census,directive-not-restored,report-memory-leaks-in-release,form-unit-not-marked,form-mark-without-form-file';
begin
  var Db: string:= FFx.Work + '\odd.sqlite';
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['index', FFx.P('odd'), '--db', Db, '--library-db', 'none'], FFx.Work, RUN_MS);
  Assert.AreEqual(0, Ran.ExitCode, Ran.Both);
  Ran:= TDLProcess.Run(TT3.Exe, ['lint-all', '--db', Db, '--library-db', 'none', '--no-reindex', '--jobs', '1', '--enable', RULES,
    '--output', FFx.Work + '\odd.txt'], FFx.Work, RUN_MS);
  Assert.DoesNotContain(Ran.Both, 'skipped for');
  var Report: string:= TFile.ReadAllText(FFx.Work + '\odd.txt');
  for var Name: string in ['Plain', 'Ansi'] do
  begin
    Assert.IsMatch(Name + '\.pas:16:\d+ .*directive-not-restored', Report);
    Assert.IsMatch(Name + 'Prog\.dpr:6:\d+ .*report-memory-leaks-in-release', Report);
  end;
  Assert.Contains(Report, 'uses-global-census: ');
end;

procedure TDLV290AssertGrowthTest.Lint_DamagedUsesClause_NoRuleFails;
begin
  var Ran: TDLProcResult:= TDLProcess.Run(TT3.Exe, ['lint', FFx.P('found\Found.pas'), '--enable', 'foreign-form-control-access'], FFx.Work, RUN_MS);
  Assert.DoesNotContain(Ran.StdErr, 'skipped for', Ran.StdErr);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290AssertGrowthTest);

end.

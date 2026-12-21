unit DLT.V220r22b.DerefCast;

/// <summary>2.2 lane R22B (N34 rows X9 / X13): a member reached through a pointer dereference or a typecast
/// binds -- a field of an inline (anonymous, variant) record reached through `P^.Sub.Code`, a member of a LIBRARY
/// pointer type dereferenced explicitly or implicitly (`TI^.TypeData`, `TI.TypeData` with TI: PTypeInfo) and a
/// further explicit `^` inside the library chain (`TI^.TypeData^.RecSize`).</summary>
/// <remarks>One fixture project is written to a scratch folder, indexed with the platform library (read only) and
/// asked, per probe (member name + receiver text), for its stored external target and its bound symbol (call edge
/// target, else the ref's own symbol). Controls: the deref / cast forms that resolved before this lane must still
/// resolve; a member the pointee or the cast type does not declare must stay unbound. Category v220r22b.</remarks>

interface

uses
  System.SysUtils, DUnitX.TestFramework;

type
  /// <summary>Raised by the fixture setup when the fixture cannot be indexed.</summary>
  ER22bSetup = class(Exception);

  /// <summary>Member accesses through a pointer dereference or a typecast.</summary>
  [TestFixture]
  [Category('v220r22b')]
  TDLV220R22bDerefCast = class
  strict private
    FWork, FDb, FSetupError: string;
    function Probe(const pName, pReceiver: string): string;
  public
    /// <summary>Writes and indexes the fixture project.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The member named at the receiver binds: the probe answers
    /// '&lt;external target&gt;|&lt;bound project symbol&gt;'.</summary>
    /// <param name="pName">The member (call or member access) name.</param>
    /// <param name="pReceiver">Its receiver text as the extractor writes it.</param>
    /// <param name="pExpected">The expected probe answer.</param>
    [Test]
    [TestCase('X9 inline record field after a deref', 'Code,P^.Sub,|X9Cases.TRec.Sub.Code')]
    [TestCase('X9 field of an inline record field', 'Tree,P^.Sub.Code,|X9Cases.TRec.Sub.Code.Tree')]
    [TestCase('X9 call through an inline record chain', 'AnonDeref,P^.Sub.Code.Tree,|X9Cases.TLeaf.AnonDeref')]
    [TestCase('X9 library pointer, explicit deref', 'TypeData,TI^,System.TypInfo.TTypeInfo.TypeData|')]
    [TestCase('X9 library pointer, implicit deref', 'TypeData,TI,System.TypInfo.TTypeInfo.TypeData|')]
    [TestCase('X9 library chain with a second deref', 'RecSize,TI^.TypeData^,System.TypInfo.TTypeData.RecSize|')]
    [TestCase('control: deref call', 'DerefMethod,P^,|X9Cases.TRec.DerefMethod')]
    [TestCase('control: deref member path', 'DerefPath,P^.Leaf,|X9Cases.TLeaf.DerefPath')]
    [TestCase('control: field deref', 'ChainDeref,Z.State^,|X9Cases.TRec.ChainDeref')]
    [TestCase('control: double deref', 'DoubleDeref,P^.Next^,|X9Cases.TRec.DoubleDeref')]
    [TestCase('control: inline pointer type', 'InlineDeref,Q^,|X9Cases.TRec.InlineDeref')]
    [TestCase('control: call result deref', 'CallDeref,GetRec^,|X9Cases.TRec.CallDeref')]
    [TestCase('control: library call result deref', 'OrdType,GetTypeData(TI)^,System.TypInfo.TTypeData.OrdType|')]
    [TestCase('control: default property element deref', 'ElemDeref,HO.List[0]^,|X9Cases.TRec.ElemDeref')]
    [TestCase('control: array pointer element', 'ArrCast,PA^[0],|X9Cases.TRec.ArrCast')]
    [TestCase('control X13: cast', 'CastCall,TFoo(X),|X9Cases.TFoo.CastCall')]
    [TestCase('control X13: cast member path', 'CastPath,TFoo(X).Leaf,|X9Cases.TLeaf.CastPath')]
    [TestCase('control X13: cast of a subscript', 'CastOfSubscript,TFoo(L[0]),|X9Cases.TFoo.CastOfSubscript')]
    [TestCase('control X13: cast of an indexed property', 'CastPathOfSubscript,TFoo(L.Items[0]).Leaf,|X9Cases.TLeaf.CastPathOfSubscript')]
    [TestCase('control X13: cast of a call', 'CastOfCall,TFoo(GetObj),|X9Cases.TFoo.CastOfCall')]
    [TestCase('control X13: unit-qualified cast', 'QualCast,X9Cases.TFoo(X),|X9Cases.TFoo.QualCast')]
    [TestCase('control X13: pointer cast deref', 'CastDeref,PRec(Ptr)^,|X9Cases.TRec.CastDeref')]
    [TestCase('control X13: pointer cast implicit deref', 'ImplicitCastDeref,PRec(Ptr),|X9Cases.TRec.ImplicitCastDeref')]
    [TestCase('control X13: library class cast', 'Sort,TStringList(X),System.Classes.TStringList.Sort|')]
    [TestCase('control X13: library field cast', 'MaxValue,TBCDField(F),Data.DB.TBCDField.MaxValue|')]
    procedure MemberBinds(const pName, pReceiver, pExpected: string);
    /// <summary>Negative controls: a member the pointee, the inline record or the cast type does not declare stays
    /// unbound (probe '|').</summary>
    /// <param name="pName">The undeclared member name.</param>
    /// <param name="pReceiver">Its receiver text.</param>
    [Test]
    [TestCase('deref', 'NoSuchDerefMember,P^')]
    [TestCase('inline record', 'NoSuchAnonMember,P^.Sub')]
    [TestCase('cast', 'NoSuchCastMember,TFoo(X)')]
    procedure UndeclaredMemberStaysUnbound(const pName, pReceiver: string);
  end;

implementation

uses
  System.IOUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.WorkDir,
  DLT.Paths;

const
  PROG = 'X9Fx';
  LIBRARY_DB = 'C:\Projects\.drag-lint\library-Win64-D13.sqlite';  // dl:ok hardcoded-absolute-path@6392 -- REVIEWED 2026-12-21 v220 R22B: the platform library DB lives at this fixed machine path; read only
  MS_PER_MIN = 60000;
  STEP_TIMEOUT_MS = 5 * MS_PER_MIN;
  MSG_LEN = 900;
  NO_TARGET = '|';
  DPR =
    'program X9Fx;'#10'{$APPTYPE CONSOLE}'#10'uses'#10'  System.SysUtils,'#10'  X9Cases in ''X9Cases.pas'';'#10 +
    'begin'#10'  RunAll;'#10'end.'#10;
  CASES =
    'unit X9Cases;'#10 +
    'interface'#10 +
    'uses'#10 +
    '  System.SysUtils, System.Classes, System.TypInfo, Data.DB;'#10 +
    'type'#10 +
    '  TLeaf = class'#10 +
    '  public'#10 +
    '    procedure DerefPath;'#10 +
    '    procedure CastPath;'#10 +
    '    procedure CastPathOfSubscript;'#10 +
    '    procedure AnonDeref;'#10 +
    '  end;'#10 +
    '  PRec = ^TRec;'#10 +
    '  TRec = record'#10 +
    '    Leaf: TLeaf;'#10 +
    '    Next: PRec;'#10 +
    '    Sub: record'#10 +
    '      case Byte of'#10 +
    '        0: (Code: record'#10 +
    '              Tree: TLeaf;'#10 +
    '            end);'#10 +
    '        1: (Lit: Integer);'#10 +
    '    end;'#10 +
    '    procedure DerefMethod;'#10 +
    '    procedure ChainDeref;'#10 +
    '    procedure DoubleDeref;'#10 +
    '    procedure InlineDeref;'#10 +
    '    procedure CallDeref;'#10 +
    '    procedure CastDeref;'#10 +
    '    procedure ArrCast;'#10 +
    '    procedure NoSuchDummy;'#10 +
    '    procedure ImplicitCastDeref;'#10 +
    '    procedure ElemDeref;'#10 +
    '  end;'#10 +
    '  TRecList = class'#10 +
    '  private'#10 +
    '    function GetItem(I: Integer): PRec;'#10 +
    '  public'#10 +
    '    property Items[I: Integer]: PRec read GetItem; default;'#10 +
    '  end;'#10 +
    '  THolderObj = class'#10 +
    '  public'#10 +
    '    List: TRecList;'#10 +
    '  end;'#10 +
    '  THolder = record'#10 +
    '    State: PRec;'#10 +
    '  end;'#10 +
    '  TRecArr = array[0..9] of TRec;'#10 +
    '  PRecArr = ^TRecArr;'#10 +
    '  TFoo = class'#10 +
    '  public'#10 +
    '    Leaf: TLeaf;'#10 +
    '    procedure CastCall;'#10 +
    '    procedure CastOfSubscript;'#10 +
    '    procedure CastOfCall;'#10 +
    '    procedure QualCast;'#10 +
    '  end;'#10 +
    'procedure RunAll;'#10 +
    'implementation'#10 +
    'procedure TLeaf.DerefPath; begin end;'#10 +
    'procedure TLeaf.CastPath; begin end;'#10 +
    'procedure TLeaf.CastPathOfSubscript; begin end;'#10 +
    'procedure TLeaf.AnonDeref; begin end;'#10 +
    'procedure TRec.ImplicitCastDeref; begin end;'#10 +
    'procedure TRec.ElemDeref; begin end;'#10 +
    'function TRecList.GetItem(I: Integer): PRec; begin Result := nil; end;'#10 +
    'procedure TRec.DerefMethod; begin end;'#10 +
    'procedure TRec.ChainDeref; begin end;'#10 +
    'procedure TRec.DoubleDeref; begin end;'#10 +
    'procedure TRec.InlineDeref; begin end;'#10 +
    'procedure TRec.CallDeref; begin end;'#10 +
    'procedure TRec.CastDeref; begin end;'#10 +
    'procedure TRec.ArrCast; begin end;'#10 +
    'procedure TRec.NoSuchDummy; begin end;'#10 +
    'procedure TFoo.CastCall; begin end;'#10 +
    'procedure TFoo.CastOfSubscript; begin end;'#10 +
    'procedure TFoo.CastOfCall; begin end;'#10 +
    'procedure TFoo.QualCast; begin end;'#10 +
    'function GetRec: PRec;'#10 +
    'begin'#10 +
    '  Result := nil;'#10 +
    'end;'#10 +
    'function GetObj: TObject;'#10 +
    'begin'#10 +
    '  Result := nil;'#10 +
    'end;'#10 +
    'procedure RunAll;'#10 +
    'var'#10 +
    '  P: PRec;'#10 +
    '  Q: ^TRec;'#10 +
    '  Z: THolder;'#10 +
    '  X: TObject;'#10 +
    '  L: TList;'#10 +
    '  TI: PTypeInfo;'#10 +
    '  F: TField;'#10 +
    '  Ptr: Pointer;'#10 +
    '  PA: PRecArr;'#10 +
    '  HO: THolderObj;'#10 +
    'begin'#10 +
    '  P^.DerefMethod;'#10 +
    '  P^.Leaf.DerefPath;'#10 +
    '  Z.State^.ChainDeref;'#10 +
    '  P^.Next^.DoubleDeref;'#10 +
    '  Q^.InlineDeref;'#10 +
    '  GetRec^.CallDeref;'#10 +
    '  P^.Sub.Code.Tree.Free;'#10 +
    '  TI^.TypeData;'#10 +
    '  P^.NoSuchDerefMember;'#10 +
    '  TFoo(X).CastCall;'#10 +
    '  TFoo(X).Leaf.CastPath;'#10 +
    '  TFoo(L[0]).CastOfSubscript;'#10 +
    '  TFoo(L.Items[0]).Leaf.CastPathOfSubscript;'#10 +
    '  TFoo(GetObj).CastOfCall;'#10 +
    '  X9Cases.TFoo(X).QualCast;'#10 +
    '  PRec(Ptr)^.CastDeref;'#10 +
    '  TStringList(X).Sort;'#10 +
    '  TBCDField(F).MaxValue := 1;'#10 +
    '  PA^[0].ArrCast;'#10 +
    '  TFoo(X).NoSuchCastMember;'#10 +
    '  P^.Sub.Code.Tree.AnonDeref;'#10 +
    '  P^.Sub.NoSuchAnonMember;'#10 +
    '  TI^.TypeData^.RecSize := 0;'#10 +
    '  GetTypeData(TI)^.OrdType := otSByte;'#10 +
    '  PRec(Ptr).ImplicitCastDeref;'#10 +
    '  HO.List[0]^.ElemDeref;'#10 +
    '  TI.TypeData;'#10 +
    'end;'#10 +
    'end.'#10;

function Engine(const pArgs: array of string): TDLProcResult;
begin
  Result:= TDLProcess.Run(TDLPaths.EngineExe, pArgs, '', STEP_TIMEOUT_MS);
end;

procedure TDLV220R22bDerefCast.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v220r22b');
  try
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, PROG + '.dpr'), DPR);
    TDLWorkDir.WriteAsciiCrlf(TPath.Combine(FWork, 'X9Cases.pas'), CASES);
    FDb:= TPath.Combine(FWork, 'x9.sqlite');
    var Ix: TDLProcResult:= Engine(['index', '--project', TPath.Combine(FWork, PROG + '.dpr'), '--db', FDb,
      '--library-db', LIBRARY_DB]);
    if not TFile.Exists(FDb) then
      raise ER22bSetup.Create('index made no db: ' + Copy(Ix.Both, 1, MSG_LEN));
  except  // dl:ok try-except-swallowed@2db5 -- REVIEWED 2026-12-21 v220 R22B: not swallowed: FSetupError keeps the message and every test asserts it is empty first
    on E: Exception do
      FSetupError:= E.Message;
  end;
end;

procedure TDLV220R22bDerefCast.TearDownFixture;
begin
  if FWork <> '' then
    TDLWorkDir.Drop(FWork);
end;

{ '<external target>|<call edge target, else the ref's own symbol>' of the call or member access named pName at
  receiver pReceiver; the resolved row wins when several refs match (MAX: '|' sorts before any text) }
function TDLV220R22bDerefCast.Probe(const pName, pReceiver: string): string;
begin
  var Sql: string:= 'SELECT MAX(COALESCE(r.external_target, '''') || ''|'' || COALESCE(s.qualified_name, ' +
    'o.qualified_name, '''')) FROM refs r LEFT JOIN call_edges e ON e.ref_id = r.id ' +
    'LEFT JOIN symbols s ON s.id = e.target_symbol_id LEFT JOIN symbols o ON o.id = r.symbol_id ' +
    'WHERE r.name_text = ''' + pName + ''' AND r.receiver_text = ''' + pReceiver + ''' ' +
    'AND r.kind IN (''call'', ''member-access'')';
  var Run: TDLProcResult:= Engine(['sql', '--query', Sql, '--db', FDb, '--json']);
  var M: TMatch:= TRegEx.Match(Run.StdOut, '"rows"\s*:\s*\[\s*\[\s*"([^"]*)"');
  if not M.Success then
    raise ER22bSetup.Create('sql gave no row for ' + pName + ' at ' + pReceiver + ': ' + Copy(Run.Both, 1, MSG_LEN));
  Result:= M.Groups[1].Value;
end;

procedure TDLV220R22bDerefCast.MemberBinds(const pName, pReceiver, pExpected: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(pExpected, Probe(pName, pReceiver), pName + ' at ' + pReceiver);
end;

procedure TDLV220R22bDerefCast.UndeclaredMemberStaysUnbound(const pName, pReceiver: string);
begin
  Assert.AreEqual('', FSetupError, 'setup');
  Assert.AreEqual(NO_TARGET, Probe(pName, pReceiver), pName + ' at ' + pReceiver);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220R22bDerefCast);

end.
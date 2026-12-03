unit DLT.T2c2.ConstTypePositionRefs;

/// <summary>Extractor batch member B: a const in a TYPE POSITION (array bound, string[N], subrange,
/// expression bound, in a type decl / record field / class field / typed var) emits a `read` ref; an
/// array element or index TYPE emits a `type_use` ref exactly once; the call universe is not widened.</summary>
/// <remarks>Twin of tests\autotest\run_const_type_position_refs.ps1 (20 checks -> 20 tests, same
/// expectations; the runner's SqliteHelper is replaced by the in-process `sql --json` verb through TFX).
/// Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework,
  System.Generics.Collections;

type
  /// <summary>run_const_type_position_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ConstTypePositionRefsTest = class
  strict private
    FCount: TDictionary<string, Integer>;
    function N(const pKey: string): Integer;
  public
    /// <summary>Indexes the fixture unit and counts the refs of every name once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the count table.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>HAZARD array bound in a type decl.</summary>
    [Test] procedure BoundInTypeDecl;
    /// <summary>HAZARD array bound in a record field.</summary>
    [Test] procedure BoundInRecordField;
    /// <summary>HAZARD array bound in a class field.</summary>
    [Test] procedure BoundInClassField;
    /// <summary>HAZARD array bound in a typed var.</summary>
    [Test] procedure BoundInTypedVar;
    /// <summary>HAZARD string [N] length.</summary>
    [Test] procedure StringLength;
    /// <summary>HAZARD subrange bound.</summary>
    [Test] procedure SubrangeBound;
    /// <summary>HAZARD expression bound, lhs.</summary>
    [Test] procedure ExpressionBoundLhs;
    /// <summary>HAZARD expression bound, rhs.</summary>
    [Test] procedure ExpressionBoundRhs;
    /// <summary>CONTROL const in another const initialiser.</summary>
    [Test] procedure ControlConstInitialiser;
    /// <summary>CONTROL ordinary expression read.</summary>
    [Test] procedure ControlPlainRead;
    /// <summary>CONTROL case label.</summary>
    [Test] procedure ControlCaseLabel;
    /// <summary>HAZARD element type under declType.</summary>
    [Test] procedure ElementTypeUnderDeclType;
    /// <summary>HAZARD element type under declVar.</summary>
    [Test] procedure ElementTypeUnderDeclVar;
    /// <summary>HAZARD array INDEX type name.</summary>
    [Test] procedure IndexTypeName;
    /// <summary>The new element-type ref is a type_use.</summary>
    [Test] procedure ElementTypeRefIsTypeUse;
    /// <summary>CONTROL element type under a record FIELD is emitted.</summary>
    [Test] procedure ControlFieldElementTypeEmitted;
    /// <summary>... and is emitted EXACTLY ONCE (a 2 is the duplicate-span shape).</summary>
    [Test] procedure FieldElementTypeExactlyOnce;
    /// <summary>A type-position const read is kind=read, not a call.</summary>
    [Test] procedure ConstReadIsNotCall;
    /// <summary>A string [N] length is not a call site.</summary>
    [Test] procedure StringLengthNotCall;
    /// <summary>An element type is not a call site.</summary>
    [Test] procedure ElementTypeNotCall;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.FX,
  DLT.Json,
  DLT.T2c2.Common;

const
  UNIT_TEXT = '''
    unit constpos;

    interface

    const
      CBoundType       = 4;
      CBoundRecField   = 4;
      CBoundClassField = 4;
      CBoundVar        = 4;
      CStrLen          = 8;
      CSubHigh         = 9;
      CExprA           = 2;
      CExprB           = 3;
      CInitSrc         = 7;
      CPlainRead       = 1;
      CCaseLabel       = 2;

    type
      TElemDeclType = record XA: Integer; end;
      TElemDeclVar  = record XB: Integer; end;
      TElemField    = record XC: Integer; end;
      TIndexEnum    = (ieAlpha, ieBeta);

      TArrInType  = array [0..CBoundType] of TElemDeclType;
      TSubRange   = 0..CSubHigh;
      TShortStr   = string [CStrLen];
      TExprBound  = array [1..CExprA * CExprB] of Integer;
      TIndexedArr = array [TIndexEnum] of Integer;

      TRecHost = record
        RF: array [0..CBoundRecField] of TElemField;
      end;

      TClsHost = class
        CF: array [0..CBoundClassField] of Integer;
      end;

    const
      CDerived = CInitSrc + 1;

    var
      GVarArr: array [0..CBoundVar] of TElemDeclVar;

    procedure Drive(V: Integer);

    implementation

    procedure Drive(V: Integer);
    var
      N: Integer;
    begin
      N:= CPlainRead;
      case V of
        CCaseLabel: N:= 1;
      end;
      Writeln(N);
    end;

    end.
    ''';
  PLAIN_NAMES: array[0..14] of string = ('CBoundType', 'CBoundRecField', 'CBoundClassField', 'CBoundVar',
    'CStrLen', 'CSubHigh', 'CExprA', 'CExprB', 'CInitSrc', 'CPlainRead', 'CCaseLabel', 'TElemDeclType',
    'TElemDeclVar', 'TElemField', 'TIndexEnum');

procedure TDLT2c2ConstTypePositionRefsTest.SetupFixture;
begin
  FCount:= TDictionary<string, Integer>.Create;
  var Src: string;
  var Dir: string:= TC2.NewDir('ConstTypePositionRefs', Src);
  TC2.Put(Src, 'constpos.pas', UNIT_TEXT);
  var Db: string:= TPath.Combine(Dir, 'constpos.sqlite');
  TFX.Index(Src, Db, Dir);
  var Count: TProc<string, string>:=
    procedure(pName, pKind: string)
    begin
      var Q: string:= 'SELECT COUNT(*) AS n FROM refs WHERE name_text LIKE ''' + pName + ''' COLLATE NOCASE';  // dl:ok sql-injection-concat@c417 -- REVIEWED 2026-12-03 DTEST2c: pName is one of the fixed identifiers of this unit's own PLAIN_NAMES list, never external input
      if pKind <> '' then
        Q:= Q + ' AND kind = ''' + pKind + '''';
      FCount.Add(pName + '|' + pKind, StrToInt(TFX.Sql(Db, Dir, Q).Cell(0, 'n')));
    end;
  for var Name: string in PLAIN_NAMES do
    Count(Name, '');
  Count('CBoundType', 'read');
  Count('CBoundType', 'call');
  Count('CStrLen', 'call');
  Count('TElemDeclType', 'type_use');
  Count('TElemDeclType', 'call');
end;

procedure TDLT2c2ConstTypePositionRefsTest.TearDownFixture;
begin
  FCount.Free;
end;

function TDLT2c2ConstTypePositionRefsTest.N(const pKey: string): Integer;
begin
  if not FCount.TryGetValue(pKey, Result) then
    Result:= -1;
end;

procedure TDLT2c2ConstTypePositionRefsTest.BoundInTypeDecl;
begin
  Assert.IsTrue(N('CBoundType|') >= 1, 'refs=' + N('CBoundType|').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.BoundInRecordField;
begin
  Assert.IsTrue(N('CBoundRecField|') >= 1, 'refs=' + N('CBoundRecField|').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.BoundInClassField;
begin
  Assert.IsTrue(N('CBoundClassField|') >= 1, 'refs=' + N('CBoundClassField|').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.BoundInTypedVar;
begin
  Assert.IsTrue(N('CBoundVar|') >= 1, 'refs=' + N('CBoundVar|').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.StringLength;
begin
  Assert.IsTrue(N('CStrLen|') >= 1, 'refs=' + N('CStrLen|').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.SubrangeBound;
begin
  Assert.IsTrue(N('CSubHigh|') >= 1, 'refs=' + N('CSubHigh|').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.ExpressionBoundLhs;
begin
  Assert.IsTrue(N('CExprA|') >= 1, 'refs=' + N('CExprA|').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.ExpressionBoundRhs;
begin
  Assert.IsTrue(N('CExprB|') >= 1, 'refs=' + N('CExprB|').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.ControlConstInitialiser;
begin
  Assert.AreEqual(1, N('CInitSrc|'), 'refs');
end;

procedure TDLT2c2ConstTypePositionRefsTest.ControlPlainRead;
begin
  Assert.AreEqual(1, N('CPlainRead|'), 'refs');
end;

procedure TDLT2c2ConstTypePositionRefsTest.ControlCaseLabel;
begin
  Assert.AreEqual(1, N('CCaseLabel|'), 'refs');
end;

procedure TDLT2c2ConstTypePositionRefsTest.ElementTypeUnderDeclType;
begin
  Assert.IsTrue(N('TElemDeclType|') >= 1, 'refs=' + N('TElemDeclType|').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.ElementTypeUnderDeclVar;
begin
  Assert.IsTrue(N('TElemDeclVar|') >= 1, 'refs=' + N('TElemDeclVar|').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.IndexTypeName;
begin
  Assert.IsTrue(N('TIndexEnum|') >= 1, 'refs=' + N('TIndexEnum|').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.ElementTypeRefIsTypeUse;
begin
  Assert.IsTrue(N('TElemDeclType|type_use') >= 1, 'type_use refs=' + N('TElemDeclType|type_use').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.ControlFieldElementTypeEmitted;
begin
  Assert.IsTrue(N('TElemField|') >= 1, 'refs=' + N('TElemField|').ToString);
end;

procedure TDLT2c2ConstTypePositionRefsTest.FieldElementTypeExactlyOnce;
begin
  Assert.AreEqual(1, N('TElemField|'), 'refs (a 2 here is the duplicate-span shape)');
end;

procedure TDLT2c2ConstTypePositionRefsTest.ConstReadIsNotCall;
begin
  Assert.AreEqual(0, N('CBoundType|call'), 'call refs');
end;

procedure TDLT2c2ConstTypePositionRefsTest.StringLengthNotCall;
begin
  Assert.AreEqual(0, N('CStrLen|call'), 'call refs');
end;

procedure TDLT2c2ConstTypePositionRefsTest.ElementTypeNotCall;
begin
  Assert.AreEqual(0, N('TElemDeclType|call'), 'call refs');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ConstTypePositionRefsTest);

end.

unit DLT.V169lintfp2.DynArrays;

/// <summary>1.69 LINT-FP2: used-before-assignment leaves dynamic-array locals alone, however the type is spelled:
/// Delphi starts them as nil, the empty array (INT-ROLL6: LFiles:= LFiles + [X] reported).</summary>
/// <remarks>The index holds a class named TArray, as every index whose closure takes in System.Generics.Collections does:
/// that class is what made TArray&lt;T&gt; look like an unmanaged class. The controls must stay reported: ordinals,
/// pointers, class references and static arrays start as stack garbage. --no-budget: on a loaded machine the per-rule time
/// budget could skip the rule for the file. Category v169lintfp2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>One index of two units, one lint-all.</summary>
  [TestFixture]
  [Category('v169lintfp2')]
  TDLV169LintFp2DynArraysTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function Reported(const pLocal: string): Boolean;
  public
    /// <summary>Writes the units, indexes them and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>TArray&lt;Integer&gt; beside a class TArray (the INT-ROLL6 sites).</summary>
    [Test] procedure GenericArray_Silent;
    /// <summary>TArray&lt;Integer&gt; passed by value to a method (the Indexer sites).</summary>
    [Test] procedure GenericArrayByValue_Silent;
    /// <summary>A named `array of Integer`.</summary>
    [Test] procedure NamedDynArray_Silent;
    /// <summary>A named TArray&lt;Integer&gt; and a generic alias.</summary>
    [Test] procedure NamedGenericArray_Silent;
    /// <summary>TBytes, which no project index declares.</summary>
    [Test] procedure Bytes_Silent;
    /// <summary>Control: an Integer.</summary>
    [Test] procedure Ordinal_Reported;
    /// <summary>Control: an Integer passed by value to a method.</summary>
    [Test] procedure OrdinalByValue_Reported;
    /// <summary>Control: a pointer.</summary>
    [Test] procedure Pointer_Reported;
    /// <summary>Control: a class reference, of the very class TArray too.</summary>
    [Test] procedure ClassReference_Reported;
    /// <summary>Control: a named static array of Integer.</summary>
    [Test] procedure NamedStaticArray_Reported;
  end;

implementation

uses
  System.SysUtils;

const
  COLL_UNIT =
    'unit uColl;'#13#10'interface'#13#10'type'#13#10'  TArray = class'#13#10'  public'#13#10'    procedure Sort;'#13#10'  end;'#13#10 +
    '  TInts = array of Integer;'#13#10'  TNamed = TArray<Integer>;'#13#10'  TVec<T> = array of T;'#13#10'  TStat = array [0 .. 3] of Integer;'#13#10 +
    '  TSink = class'#13#10'  public'#13#10'    procedure Take(const A: TArray<Integer>);'#13#10'    procedure TakeNum(A: Integer);'#13#10'  end;'#13#10 +
    'implementation'#13#10'procedure TArray.Sort;'#13#10'begin'#13#10'end;'#13#10 +
    'procedure TSink.Take(const A: TArray<Integer>);'#13#10'begin'#13#10'end;'#13#10'procedure TSink.TakeNum(A: Integer);'#13#10'begin'#13#10'end;'#13#10'end.'#13#10;
  USE_UNIT =
    'unit uUse;'#13#10'interface'#13#10'uses System.SysUtils, uColl;'#13#10'function Run(B: Boolean; S: TSink): Integer;'#13#10'implementation'#13#10 +
    'function Run(B: Boolean; S: TSink): Integer;'#13#10'var'#13#10'  ArrGen: TArray<Integer>;'#13#10'  ArrArg: TArray<Integer>;'#13#10 +
    '  ArrInts: TInts;'#13#10'  ArrNamed: TNamed;'#13#10'  ArrVec: TVec<Integer>;'#13#10'  ArrBytes: TBytes;'#13#10 +
    '  OrdOne: Integer;'#13#10'  OrdArg: Integer;'#13#10'  PtrOne: PInteger;'#13#10'  ObjOne: TSink;'#13#10'  ObjArr: uColl.TArray;'#13#10'  StatOne: TStat;'#13#10'begin'#13#10 +
    '  if B then'#13#10'  begin'#13#10'    ArrGen:= ArrGen + [1];'#13#10'    ArrArg:= [1];'#13#10'    ArrInts:= ArrInts + [1];'#13#10'    ArrNamed:= ArrNamed + [1];'#13#10 +
    '    ArrVec:= ArrVec + [1];'#13#10'    ArrBytes:= ArrBytes + [1];'#13#10'    OrdOne:= 1;'#13#10'    OrdArg:= 1;'#13#10'    PtrOne:= nil;'#13#10 +
    '    ObjOne:= nil;'#13#10'    ObjArr:= nil;'#13#10'    StatOne:= Default(TStat);'#13#10'  end;'#13#10 +
    '  S.Take(ArrArg);'#13#10'  S.TakeNum(OrdArg);'#13#10'  Result:= Length(ArrGen);'#13#10'  Result:= Result + Length(ArrInts);'#13#10 +
    '  Result:= Result + Length(ArrNamed);'#13#10'  Result:= Result + Length(ArrVec);'#13#10'  Result:= Result + Length(ArrBytes);'#13#10 +
    '  Result:= Result + OrdOne;'#13#10'  Result:= Result + PtrOne^;'#13#10'  Result:= Result + StatOne[2];'#13#10 +
    '  ObjOne.TakeNum(1);'#13#10'  ObjArr.Sort;'#13#10'end;'#13#10'end.'#13#10;

{ TDLV169LintFp2DynArraysTest }

procedure TDLV169LintFp2DynArraysTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169lintfp2-dyn');
  FFx.Put('src\uColl.pas', COLL_UNIT);
  FFx.Put('src\uUse.pas', USE_UNIT);
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', 'none', '--quiet']).ExitCode, 'index exit code');
  var R: TDLRunResult:= TTwinKit.Eng(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--quiet', '--no-budget', '--library-db', 'none', '--json']);
  Assert.IsFalse(R.StdErr.Contains('FATAL'), R.StdErr);  { a run that dies reports nothing: every _Silent test would pass }
  FAll:= TTwinKit.FindsOf(R.StdOut);
end;

procedure TDLV169LintFp2DynArraysTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169LintFp2DynArraysTest.Reported(const pLocal: string): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in FAll do
    if (F.Rule = 'used-before-assignment') and F.Msg.ToLower.Contains('"' + pLocal.ToLower + '"') then Exit(True);
end;

procedure TDLV169LintFp2DynArraysTest.GenericArray_Silent;
begin
  Assert.IsFalse(Reported('ArrGen'));
end;

procedure TDLV169LintFp2DynArraysTest.GenericArrayByValue_Silent;
begin
  Assert.IsFalse(Reported('ArrArg'));
end;

procedure TDLV169LintFp2DynArraysTest.NamedDynArray_Silent;
begin
  Assert.IsFalse(Reported('ArrInts'));
end;

procedure TDLV169LintFp2DynArraysTest.NamedGenericArray_Silent;
begin
  Assert.IsFalse(Reported('ArrNamed'), 'TNamed');
  Assert.IsFalse(Reported('ArrVec'), 'TVec<T>');
end;

procedure TDLV169LintFp2DynArraysTest.Bytes_Silent;
begin
  Assert.IsFalse(Reported('ArrBytes'));
end;

procedure TDLV169LintFp2DynArraysTest.Ordinal_Reported;
begin
  Assert.IsTrue(Reported('OrdOne'));
end;

procedure TDLV169LintFp2DynArraysTest.OrdinalByValue_Reported;
begin
  Assert.IsTrue(Reported('OrdArg'));
end;

procedure TDLV169LintFp2DynArraysTest.Pointer_Reported;
begin
  Assert.IsTrue(Reported('PtrOne'));
end;

procedure TDLV169LintFp2DynArraysTest.ClassReference_Reported;
begin
  Assert.IsTrue(Reported('ObjOne'), 'TSink');
  Assert.IsTrue(Reported('ObjArr'), 'the class TArray');
end;

procedure TDLV169LintFp2DynArraysTest.NamedStaticArray_Reported;
begin
  Assert.IsTrue(Reported('StatOne'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169LintFp2DynArraysTest);

end.
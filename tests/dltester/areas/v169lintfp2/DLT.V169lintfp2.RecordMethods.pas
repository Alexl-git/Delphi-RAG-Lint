unit DLT.V169lintfp2.RecordMethods;

/// <summary>1.69 LINT-FP2: read-never-assigned takes a method call on a record-typed field as a possible write (ORM3
/// TDLLookupCache_SERVER.FLock: TLightweightMREW, used only through BeginRead / EndWrite).</summary>
/// <remarks>The controls must stay reported: a class-typed field that is never created, a record of which only a field is
/// read, a pointer to a record, a class method. Category v169lintfp2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine,
  DLT.T2c4.Common,
  DLT.TwinKit;

type
  /// <summary>A library index, a project index and one lint-all of the project.</summary>
  [TestFixture]
  [Category('v169lintfp2')]
  TDLV169LintFp2RecordMethodsTest = class
  strict private
    FFx : TC4Fx;
    FAll: TArray<TTwinFind>;
    function Reported(const pField: string): Boolean;
  public
    /// <summary>Writes the units, indexes both folders and runs lint-all once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>The ORM3 shape: the record is declared in the library.</summary>
    [Test] procedure LibraryRecord_Silent;
    /// <summary>The record is declared in the project.</summary>
    [Test] procedure ProjectRecord_Silent;
    /// <summary>The field's type is an alias of the record.</summary>
    [Test] procedure AliasOfRecord_Silent;
    /// <summary>A method of an element of a static array of records.</summary>
    [Test] procedure ArrayElement_Silent;
    /// <summary>A method of a record inside the record.</summary>
    [Test] procedure NestedRecord_Silent;
    /// <summary>Control: a class-typed field that is never created.</summary>
    [Test] procedure ClassField_Reported;
    /// <summary>Control: only a field of the record is read.</summary>
    [Test] procedure RecordFieldRead_Reported;
    /// <summary>Control: the method belongs to an object the record points to.</summary>
    [Test] procedure ObjectInsideRecord_Reported;
    /// <summary>Control: a pointer to a record, called with and without ^.</summary>
    [Test] procedure PointerToRecord_Reported;
    /// <summary>Control: an element of a dynamic array that nothing sizes; the call cannot size it.</summary>
    [Test] procedure DynArrayElement_Reported;
    /// <summary>Control: a class method has no Self to change.</summary>
    [Test] procedure ClassMethod_Reported;
  end;

implementation

uses
  System.SysUtils;

const
  LIB_UNIT =
    'unit uLibLock;'#13#10'interface'#13#10'type'#13#10'  TLibLock = record'#13#10'  private'#13#10'    FRaw: Pointer;'#13#10'  public'#13#10 +
    '    procedure BeginRead;'#13#10'  end;'#13#10'implementation'#13#10'procedure TLibLock.BeginRead;'#13#10'begin'#13#10'  FRaw:= nil;'#13#10'end;'#13#10'end.'#13#10;
  MAIN_UNIT =
    'unit uOwner;'#13#10'interface'#13#10'uses uLibLock;'#13#10'type'#13#10 +
    '  TObj = class'#13#10'  public'#13#10'    procedure Go;'#13#10'  end;'#13#10 +
    '  TRecLock = record'#13#10'    Count: Integer;'#13#10'    procedure Enter;'#13#10'    class function Zero: Integer; static;'#13#10'  end;'#13#10 +
    '  PRecLock = ^TRecLock;'#13#10'  TAlsLock = TRecLock;'#13#10 +
    '  TNest = record'#13#10'    Lock: TRecLock;'#13#10'    Obj: TObj;'#13#10'  end;'#13#10 +
    '  TOwner = class'#13#10'  private'#13#10'    FLib: TLibLock;'#13#10'    FPrj: TRecLock;'#13#10'    FAls: TAlsLock;'#13#10 +
    '    FArr: array [0 .. 1] of TRecLock;'#13#10'    FNest: TNest;'#13#10'    FObj: TObj;'#13#10'    FCnt: TRecLock;'#13#10'    FHold: TNest;'#13#10 +
    '    FPtr: PRecLock;'#13#10'    FDyn: TArray<TRecLock>;'#13#10'    FStat: TRecLock;'#13#10'  public'#13#10'    function Run: Integer;'#13#10'  end;'#13#10'implementation'#13#10 +
    'procedure TObj.Go;'#13#10'begin'#13#10'end;'#13#10'procedure TRecLock.Enter;'#13#10'begin'#13#10'  Inc(Count);'#13#10'end;'#13#10 +
    'class function TRecLock.Zero: Integer;'#13#10'begin'#13#10'  Result:= 0;'#13#10'end;'#13#10 +
    'function TOwner.Run: Integer;'#13#10'begin'#13#10'  FLib.BeginRead;'#13#10'  FPrj.Enter;'#13#10'  FAls.Enter;'#13#10'  FArr[1].Enter;'#13#10 +
    '  FNest.Lock.Enter;'#13#10'  FObj.Go;'#13#10'  FHold.Obj.Go;'#13#10'  FPtr^.Enter;'#13#10'  FPtr.Enter;'#13#10'  FDyn[0].Enter;'#13#10'  Result:= FCnt.Count + FStat.Zero;'#13#10'end;'#13#10'end.'#13#10;

{ TDLV169LintFp2RecordMethodsTest }

procedure TDLV169LintFp2RecordMethodsTest.SetupFixture;
begin
  FFx:= TC4Fx.Create('v169lintfp2-rec');
  FFx.Put('lib\uLibLock.pas', LIB_UNIT);
  FFx.Put('src\uOwner.pas', MAIN_UNIT);
  FFx.Put('empty.json', '{ }');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('lib'), '--db', FFx.P('lib.sqlite'), '--library-db', 'none', '--quiet']).ExitCode, 'index lib');
  Assert.AreEqual(0, TTwinKit.Eng(FFx, ['index', FFx.P('src'), '--db', FFx.Db, '--library-db', FFx.P('lib.sqlite'), '--quiet']).ExitCode, 'index src');
  var R: TDLRunResult:= TTwinKit.Eng(FFx, ['lint-all', '--db', FFx.Db, '--config', FFx.P('empty.json'), '--enable', 'read-never-assigned', '--quiet',
    '--library-db', FFx.P('lib.sqlite'), '--json']);
  Assert.IsFalse(R.StdErr.Contains('FATAL'), R.StdErr);  { a run that dies reports nothing: every _Silent test would pass }
  FAll:= TTwinKit.FindsOf(R.StdOut);
end;

procedure TDLV169LintFp2RecordMethodsTest.TearDownFixture;
begin
  FreeAndNil(FFx);
end;

function TDLV169LintFp2RecordMethodsTest.Reported(const pField: string): Boolean;
begin
  Result:= False;
  for var F: TTwinFind in FAll do
    if (F.Rule = 'read-never-assigned') and F.Msg.Contains('TOwner.' + pField + ' is read') then Exit(True);
end;

procedure TDLV169LintFp2RecordMethodsTest.LibraryRecord_Silent;
begin
  Assert.IsFalse(Reported('FLib'));
end;

procedure TDLV169LintFp2RecordMethodsTest.ProjectRecord_Silent;
begin
  Assert.IsFalse(Reported('FPrj'));
end;

procedure TDLV169LintFp2RecordMethodsTest.AliasOfRecord_Silent;
begin
  Assert.IsFalse(Reported('FAls'));
end;

procedure TDLV169LintFp2RecordMethodsTest.ArrayElement_Silent;
begin
  Assert.IsFalse(Reported('FArr'));
end;

procedure TDLV169LintFp2RecordMethodsTest.NestedRecord_Silent;
begin
  Assert.IsFalse(Reported('FNest'));
end;

procedure TDLV169LintFp2RecordMethodsTest.ClassField_Reported;
begin
  Assert.IsTrue(Reported('FObj'));
end;

procedure TDLV169LintFp2RecordMethodsTest.RecordFieldRead_Reported;
begin
  Assert.IsTrue(Reported('FCnt'));
end;

procedure TDLV169LintFp2RecordMethodsTest.ObjectInsideRecord_Reported;
begin
  Assert.IsTrue(Reported('FHold'));
end;

procedure TDLV169LintFp2RecordMethodsTest.PointerToRecord_Reported;
begin
  Assert.IsTrue(Reported('FPtr'));
end;

procedure TDLV169LintFp2RecordMethodsTest.DynArrayElement_Reported;
begin
  Assert.IsTrue(Reported('FDyn'));
end;

procedure TDLV169LintFp2RecordMethodsTest.ClassMethod_Reported;
begin
  Assert.IsTrue(Reported('FStat'));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169LintFp2RecordMethodsTest);

end.
unit DLT.V171smallfix.FreedByHelper;

/// <summary>global-set-in-initialization-never-freed and a global handed to a routine: silent when the resolved routine (of the
/// project or of the library index) frees that parameter, reported when it does not.</summary>
/// <remarks>Two scratch folders: a library unit indexed on its own and a project unit indexed against it. Category
/// v171smallfix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The freed-by-a-helper cases of global-set-in-initialization-never-freed.</summary>
  [TestFixture]
  [Category('v171smallfix')]
  TDLV171SmallfixFreedByHelperTest = class
  strict private
    FMessages: string;
    function Reported(const pName: string): Boolean;
  public
    /// <summary>Indexes the library and the project, lints once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>A helper that frees its parameter silences the variable.</summary>
    /// <param name="pName">The global variable.</param>
    [Test]
    [TestCase('LibraryVarParam', 'GLibFreed')]
    [TestCase('LibrarySecondParam', 'GLibSecond')]
    [TestCase('ProjectViaLocalCopy', 'GProjCopy')]
    [TestCase('ProjectCastFree', 'GProjCast')]
    [TestCase('FreeAndNilOfACast', 'GCastArg')]
    procedure FreedParameterIsSilent(const pName: string);
    /// <summary>A helper that does not free that parameter keeps the report.</summary>
    /// <param name="pName">The global variable.</param>
    [Test]
    [TestCase('NeverPassed', 'GLeaked')]
    [TestCase('LibraryOnlyLooks', 'GLibKept')]
    [TestCase('FreeOnlyInAComment', 'GLibComment')]
    [TestCase('OtherParamIsFreed', 'GOtherParam')]
    [TestCase('MemberOfParamIsFreed', 'GProjMember')]
    procedure KeptParameterIsReported(const pName: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T2c4.Common,
  DLT.T3s1.Common,
  DLT.T5bs1.Common;

const
  RULE = 'global-set-in-initialization-never-freed';
  LIB_UNIT = '''
    unit uLibTools;

    interface

    procedure LibDispose(var AObject);
    procedure LibLook(var AObject);
    procedure LibComment(var AObject);
    procedure LibSecond(AFirst, ASecond: TObject);

    implementation

    uses
      System.SysUtils;

    procedure LibDispose(var AObject);
    begin
      if TObject(AObject) <> nil then
        FreeAndNil(TObject(AObject));
    end;

    procedure LibLook(var AObject);
    begin
      if TObject(AObject) = nil then
        Abort;
    end;

    procedure LibComment(var AObject);
    begin
      // the caller calls FreeAndNil(AObject) or TObject(AObject).Free
    end;

    procedure LibSecond(AFirst, ASecond: TObject);
    begin
      ASecond.Free;
    end;

    end.

    ''';
  APP_UNIT = '''
    unit uApp;

    interface

    uses
      System.Classes, System.SysUtils;

    var
      GLeaked, GLibFreed, GLibSecond, GLibKept, GLibComment, GOtherParam: TStringList;
      GProjCopy, GProjCast, GProjMember, GCastArg: TStringList;

    implementation

    uses
      uLibTools;

    procedure DropCopy(var AList: TStringList);
    var
      Old: TObject;
    begin
      Old := AList;
      AList := nil;
      Old.Free;
    end;

    procedure DropCast(AList: Pointer);
    begin
      TObject(AList).Free;
    end;

    procedure DropMember(AList: TStringList);
    begin
      AList.Objects[0].Free;
    end;

    initialization
      GLeaked := TStringList.Create;
      GLibFreed := TStringList.Create;
      GLibSecond := TStringList.Create;
      GLibKept := TStringList.Create;
      GLibComment := TStringList.Create;
      GOtherParam := TStringList.Create;
      GProjCopy := TStringList.Create;
      GProjCast := TStringList.Create;
      GProjMember := TStringList.Create;
      GCastArg := TStringList.Create;
    finalization
      LibDispose(GLibFreed);
      LibSecond(nil, GLibSecond);
      LibLook(GLibKept);
      LibComment(GLibComment);
      LibSecond(GOtherParam, nil);
      DropCopy(GProjCopy);
      DropCast(GProjCast);
      DropMember(GProjMember);
      FreeAndNil(TObject(GCastArg));
    end.

    ''';

procedure TDLV171SmallfixFreedByHelperTest.SetupFixture;
begin
  var Fx: TC4Fx:= TC4Fx.Create('v171smallfixfree');
  try
    ForceDirectories(Fx.P('lib'));  // dl:ok ignored-must-use-result@5bbc -- REVIEWED 2026-12-20: scratch setup; a failure shows in the next write
    ForceDirectories(Fx.P('app'));  // dl:ok ignored-must-use-result@281b -- REVIEWED 2026-12-20: scratch setup; a failure shows in the next write
    Fx.Put('lib\uLibTools.pas', LIB_UNIT);
    Fx.Put('app\uApp.pas', APP_UNIT);
    var Lib: string:= Fx.P('lib.sqlite');
    var Db: string:= Fx.P('app.sqlite');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Lib, '--library-db', 'none']);
    TT3.Go(Fx, ['index', Fx.P('app'), '--db', Db, '--library-db', Lib]);
    FMessages:= '';
    for var F: TTwinFind in TT5.OfRule(TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', Lib, '--rule', RULE]), RULE) do
      FMessages:= FMessages + F.Msg + #10;
  finally
    Fx.Free;
  end;
end;

function TDLV171SmallfixFreedByHelperTest.Reported(const pName: string): Boolean;
begin
  Result:= FMessages.Contains(pName + ' is set to a new TStringList');
end;

procedure TDLV171SmallfixFreedByHelperTest.FreedParameterIsSilent(const pName: string);
begin
  Assert.IsTrue(Reported('GLeaked'), 'positive control: the rule runs. ' + FMessages);
  Assert.IsFalse(Reported(pName), FMessages);
end;

procedure TDLV171SmallfixFreedByHelperTest.KeptParameterIsReported(const pName: string);
begin
  Assert.IsTrue(Reported(pName), FMessages);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171SmallfixFreedByHelperTest);

end.
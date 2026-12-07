unit DLT.T4cs4.ProptreeFields;

/// <summary>Twin of run_proptree_fields.ps1 (proptree R4, Track 3 Task 4): `proptree --qname FieldFix.TFieldFix --format json` emits public / published FIELDS as leaves (member_kind = field; a plain field is_writable = true, a class const is_writable = false, a published-section field keeps its real visibility 'published'); the private field is absent; with --min-visibility published NO field leaf survives, the published-section field FBtn included.</summary>
/// <remarks>18 runner checks -> 18 tests, 1:1. Spawned engine; the JSON is read as {properties:[{path, member_kind, is_writable, visibility}]}. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_proptree_fields.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4ProptreeFieldsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ProptreeFieldsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common;

const
  ID_INDEX = 'index exits 0';
  ID_PUB_EXIT = '--min-visibility public: exits 0';
  ID_PUB_JSON = '--min-visibility public: --format json parses as JSON';
  ID_HAS_FTHING = 'has ''FThing''';
  ID_HAS_KMAX = 'has ''KMax''';
  ID_HAS_FBTN = 'has ''FBtn''';
  ID_NO_FPRIV = 'excludes ''FPrivate''';
  ID_FT_KIND = 'FThing.member_kind == ''field''';
  ID_FT_WRITE = 'FThing.is_writable == true';
  ID_KM_WRITE = 'KMax.is_writable == false';
  ID_KM_KIND = 'KMax.member_kind == ''field''';
  ID_FB_KIND = 'FBtn.member_kind == ''field''';
  ID_FB_VIS = 'FBtn.visibility == ''published'' (real, unclamped)';
  ID_P_EXIT = '--min-visibility published: exits 0';
  ID_P_NOFIELD = '--min-visibility published: no member_kind=field leaves';
  ID_P_NOFT = '--min-visibility published: excludes FThing';
  ID_P_NOKM = '--min-visibility published: excludes KMax';
  ID_P_NOFB = '--min-visibility published: excludes FBtn (published-section FIELD still barred)';

/// <summary>The leaf whose path is pPath in the properties array; nil when absent.</summary>
function Leaf(pJ: TJSONValue; const pPath: string): TJSONObject;
begin
  Result:= nil;
  if pJ = nil then
    Exit;
  for var O: TJSONObject in C4Objs(pJ, 'properties') do
    if C4Str(O, 'path') = pPath then
      Exit(O);
end;

/// <summary>All leaf paths joined, for the failure detail.</summary>
function Paths(pJ: TJSONValue): string;
begin
  Result:= 'paths=';
  if pJ <> nil then
    for var O: TJSONObject in C4Objs(pJ, 'properties') do
      Result:= Result + C4Str(O, 'path') + ', ';
end;

/// <summary>Whether a leaf's boolean member is exactly pWant (absent counts as not equal).</summary>
function BoolIs(pLeaf: TJSONObject; const pKey: string; pWant: Boolean): Boolean;
begin
  var V: TJSONValue:= (if pLeaf = nil then nil else pLeaf.GetValue(pKey));
  Result:= (V is TJSONBool) and (TJSONBool(V).AsBoolean = pWant);
end;

procedure TDLT4cs4ProptreeFieldsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4proptreefields');
  try
    Fx.Put('fixture\FieldFix.pas', '''
      unit FieldFix;
      interface
      type
        TFieldFix = class(TPersistent)
        private
          FPrivate: Integer;
        public
          FThing: Integer;
          const KMax: Integer = 5;
        published
          FBtn: TObject;
        end;
      implementation
      end.
      ''');
    var Db: string:= Fx.P('fieldfix.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.P('fixture'), '--db', Db]);
    FRec.Add(ID_INDEX, Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode) + '; ' + Ix.Both);
    var Pub: TDLProcResult:= TT3.Go(Fx, ['proptree', '--qname', 'FieldFix.TFieldFix', '--min-visibility', 'public', '--format', 'json', '--db', Db]);
    FRec.Add(ID_PUB_EXIT, Pub.ExitCode = 0, 'exit=' + IntToStr(Pub.ExitCode));
    var J: TJSONValue:= TJSONObject.ParseJSONValue(Pub.StdOut);
    try
      FRec.Add(ID_PUB_JSON, J <> nil, 'raw=' + Pub.StdOut);
      var Ft: TJSONObject:= Leaf(J, 'FThing');
      var Km: TJSONObject:= Leaf(J, 'KMax');
      var Fb: TJSONObject:= Leaf(J, 'FBtn');
      FRec.Add(ID_HAS_FTHING, Ft <> nil, Paths(J));
      FRec.Add(ID_HAS_KMAX, Km <> nil, Paths(J));
      FRec.Add(ID_HAS_FBTN, Fb <> nil, Paths(J));
      FRec.Add(ID_NO_FPRIV, (J <> nil) and (Leaf(J, 'FPrivate') = nil), Paths(J));
      FRec.Add(ID_FT_KIND, (Ft <> nil) and (C4Str(Ft, 'member_kind') = 'field'), 'member_kind');
      FRec.Add(ID_FT_WRITE, BoolIs(Ft, 'is_writable', True), 'is_writable');
      FRec.Add(ID_KM_WRITE, BoolIs(Km, 'is_writable', False), 'is_writable');
      FRec.Add(ID_KM_KIND, (Km <> nil) and (C4Str(Km, 'member_kind') = 'field'), 'member_kind');
      FRec.Add(ID_FB_KIND, (Fb <> nil) and (C4Str(Fb, 'member_kind') = 'field'), 'member_kind');
      FRec.Add(ID_FB_VIS, (Fb <> nil) and (C4Str(Fb, 'visibility') = 'published'), 'visibility');
    finally
      J.Free;
    end;
    var Pb: TDLProcResult:= TT3.Go(Fx, ['proptree', '--qname', 'FieldFix.TFieldFix', '--min-visibility', 'published', '--format', 'json', '--db', Db]);
    FRec.Add(ID_P_EXIT, Pb.ExitCode = 0, 'exit=' + IntToStr(Pb.ExitCode));
    var J2: TJSONValue:= TJSONObject.ParseJSONValue(Pb.StdOut);
    try
      var Fields: Integer:= 0;
      if J2 <> nil then
        for var O: TJSONObject in C4Objs(J2, 'properties') do
          if C4Str(O, 'member_kind') = 'field' then
            Inc(Fields);
      FRec.Add(ID_P_NOFIELD, (J2 <> nil) and (Fields = 0), Paths(J2));
      FRec.Add(ID_P_NOFT, (J2 <> nil) and (Leaf(J2, 'FThing') = nil), Paths(J2));
      FRec.Add(ID_P_NOKM, (J2 <> nil) and (Leaf(J2, 'KMax') = nil), Paths(J2));
      FRec.Add(ID_P_NOFB, (J2 <> nil) and (Leaf(J2, 'FBtn') = nil), Paths(J2));
    finally
      J2.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4ProptreeFieldsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4ProptreeFieldsTest.T1ProptreeFieldsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ProptreeFieldsCheck', [ID_INDEX, ID_PUB_EXIT, ID_PUB_JSON, ID_HAS_FTHING, ID_HAS_KMAX, ID_HAS_FBTN, ID_NO_FPRIV,
    ID_FT_KIND, ID_FT_WRITE, ID_KM_WRITE, ID_KM_KIND, ID_FB_KIND, ID_FB_VIS, ID_P_EXIT, ID_P_NOFIELD, ID_P_NOFT, ID_P_NOKM, ID_P_NOFB]);
  TDUnitX.RegisterTestFixture(TDLT4cs4ProptreeFieldsTest);

end.

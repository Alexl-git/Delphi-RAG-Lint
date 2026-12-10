unit DLT.T4fs2.HoverMemberOverloadGuard;

/// <summary>Twin of run_hover_member_overload_guard.ps1 (1.52.2 / 1.52.3 HOVER-OVL): the member a dotted call site means is picked by
/// the call's ARGUMENT COUNT across the receiver type and its ancestors, before visibility (`typeat --format json` pins the lookup hover
/// shares). Cases 1-6 of fixture Ovl.pas; cases 2 and 4 are the positive control (the leaf's own member must still win).</summary>
/// <remarks>One test per Check line of the runner (7). Every engine call is spawned; the fixture lives in a TC4Fx scratch folder. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_member_overload_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2HoverMemberOverloadGuardTest = class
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
    procedure T1HoverMemberOverloadGuardCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.T4fs2.Common;

const
  FIXTURE = '''
    unit Ovl;

    interface

    type
      TBase = class
      public
        function Format(Indentation: Integer = 4): string; overload;
      end;
      TMid = class(TBase)
      end;
      TLeaf = class(TMid)
      protected
        procedure Format(Builder: TObject; const ParentIdent, Ident: string); overload;
        procedure Done;
      end;

    procedure Use(L: TLeaf; Sb: TObject);

    implementation

    function TBase.Format(Indentation: Integer): string; begin Result:= ''; end;
    procedure TLeaf.Format(Builder: TObject; const ParentIdent, Ident: string); begin end;
    procedure TLeaf.Done; begin end;

    procedure Use(L: TLeaf; Sb: TObject);
    begin
      L.Format(2);
      L.Format(Sb, 'a', 'b');
      L.Format();
      L.Format(Sb,
        'a', 'b');
      L.Format(
        2 { one argument }
      );
      L.Done(1, 2);
    end;

    end.

    ''';

type
  TCase = record
    N: string;
    L, C: Integer;
    W: string;
  end;

const
  CASES: array[0..5] of TCase = (
    (N: '1 L.Format(2): the ancestor''s 0..1-parameter Format'; L: 28; C: 6; W: 'Ovl.TBase.Format'),
    (N: '2 L.Format(Sb, ''a'', ''b''): the leaf''s own 3-parameter Format'; L: 29; C: 6; W: 'Ovl.TLeaf.Format'),
    (N: '3 L.Format(): the default parameter fits the ancestor''s'; L: 30; C: 6; W: 'Ovl.TBase.Format'),
    (N: '4 L.Format(Sb, / ''a'', ''b''): 3 args over 2 lines: the leaf''s'; L: 31; C: 6; W: 'Ovl.TLeaf.Format'),
    (N: '6 L.Format( / 2 / ): 1 arg over 3 lines: the ancestor''s (HOVER-OVL)'; L: 33; C: 6; W: 'Ovl.TBase.Format'),
    (N: '5 L.Done(1, 2): nothing fits: nearest, as before'; L: 36; C: 5; W: 'Ovl.TLeaf.Done'));

procedure TDLT4fs2HoverMemberOverloadGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2hovl');
  try
    Fx.Put('src\Ovl.pas', FIXTURE);
    var Db: string:= Fx.P('ovl.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add('fixture index built', FileExists(Db));
    for var K: TCase in CASES do
    begin
      var Raw: string:= TS2.Txt(Fx, ['typeat', Fx.P('src\Ovl.pas') + ':' + IntToStr(K.L) + ':' + IntToStr(K.C), '--format', 'json', '--db', Db]);
      var J: TJSONObject:= TS2.Obj(Raw);
      try
        var Got: string:= '<no json>';
        if J <> nil then
          Got:= J.GetValue<string>('resolved', '');
        FRec.Add(K.N, Got = K.W, 'resolved=' + Got);
      finally
        J.Free;
      end;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2HoverMemberOverloadGuardTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2HoverMemberOverloadGuardTest.T1HoverMemberOverloadGuardCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure Register4fs2HoverOvl;
begin
  var Ids: TArray<string>:= ['fixture index built'];
  for var K: TCase in CASES do
    Ids:= Ids + [K.N];
  TC4Registry.Add('T1HoverMemberOverloadGuardCheck', Ids);
end;

initialization
  Register4fs2HoverOvl;
  TDUnitX.RegisterTestFixture(TDLT4fs2HoverMemberOverloadGuardTest);

end.

unit DLT.T4fs2.HoverInterfaceImplementors;

/// <summary>Twin of run_hover_interface_implementors.ps1: hovering an INTERFACE names its implementing classes under an "Implemented by"
/// label and its extending interfaces separately ("Extended by"); an interface with no implementor fabricates none (absence control); more
/// implementors than the cap (6) report the truncation "(+N more)" and show at most the cap; hover --format json carries the same fact.</summary>
/// <remarks>One test per Check line of the runner (11). Every engine call is spawned; the fixture lives in a TC4Fx scratch folder. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_interface_implementors.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2HoverInterfaceImplementorsTest = class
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
    procedure T1HoverInterfaceImplementorsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4fs2.Common;

const
  CAP = 6;
  HEAD = '''
    unit uFix;

    interface

    type
      IWorker = interface
        ['{11111111-1111-1111-1111-111111111111}']
        function Work: Integer;
      end;

      ISuperWorker = interface(IWorker)
        ['{22222222-2222-2222-2222-222222222222}']
        function Extra: Integer;
      end;

      ILonely = interface
        ['{33333333-3333-3333-3333-333333333333}']
        procedure NobodyImplementsThis;
      end;

      ICrowd = interface
        ['{44444444-4444-4444-4444-444444444444}']
        procedure Go;
      end;

      TWorkerAlpha = class(TInterfacedObject, IWorker)
      public
        function Work: Integer;
      end;

      TWorkerBeta = class(TInterfacedObject, IWorker)
      public
        function Work: Integer;
      end;

    ''';
  MID = '''

    implementation

    function TWorkerAlpha.Work: Integer;
    begin
      Result := 1;
    end;

    function TWorkerBeta.Work: Integer;
    begin
      Result := 2;
    end;

    ''';
  TAIL = '''

    end.
    ''';

function FixtureText: string;
begin
  var Decls: string:= '';
  var Impls: string:= '';
  for var I: Integer:= 1 to CAP + 1 do
  begin
    Decls:= Decls + '  TCrowd' + IntToStr(I) + ' = class(TInterfacedObject, ICrowd)'#13#10'  public'#13#10'    procedure Go;'#13#10'  end;'#13#10;
    Impls:= Impls + 'procedure TCrowd' + IntToStr(I) + '.Go;'#13#10'begin'#13#10'end;'#13#10#13#10;
  end;
  Result:= HEAD + Decls + MID + Impls + TAIL;
end;

procedure TDLT4fs2HoverInterfaceImplementorsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2hifi');
  try
    Fx.Put('src\uFix.pas', FixtureText);
    var Db: string:= Fx.P('fx.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add('V the fixture index was built', FileExists(Db), Db);
    var Desc: string:= TS2.Txt(Fx, ['query', 'descendants', '--of', 'IWorker', '--db', Db]).Replace(#13#10, ' ').Replace(#10, ' ');
    FRec.Add('V2 POSITIVE CONTROL the index knows TWorkerAlpha descends from IWorker', TS2.Rx(Desc, 'TWorkerAlpha'), Desc);
    var HWorker: string:= TS2.Hover(Fx, Db, 'uFix.IWorker', 'md');
    var HLonely: string:= TS2.Hover(Fx, Db, 'uFix.ILonely', 'md');
    var HCrowd: string:= TS2.Hover(Fx, Db, 'uFix.ICrowd', 'md');
    FRec.Add('P1 POSITIVE CONTROL hover resolves the interface symbol', TS2.Rx(HWorker, 'uFix\.IWorker'), IntToStr(HWorker.Length) + ' bytes');
    FRec.Add('T1 hover on an interface names its IMPLEMENTING CLASSES', TS2.Rx(HWorker, 'TWorkerAlpha') and TS2.Rx(HWorker, 'TWorkerBeta'),
      TS2.Cut(HWorker));
    FRec.Add('T2 the implementors appear under an Implemented-by label', TS2.Rx(HWorker, 'implemented by:'), TS2.Cut(HWorker));
    FRec.Add('T3 a DERIVED INTERFACE is reported separately, not as an implementation',
      TS2.Rx(HWorker, 'extended by:') and TS2.Rx(HWorker, 'ISuperWorker'), TS2.Cut(HWorker));
    FRec.Add('T3b the derived interface is NOT listed as an implementing class', not TS2.Rx(HWorker, 'implemented by:[^'#13#10']*ISuperWorker'),
      TS2.Cut(HWorker));
    FRec.Add('T4 ABSENCE CONTROL an interface with NO implementor does not fabricate one', not TS2.Rx(HLonely, 'implemented by:'), TS2.Cut(HLonely));
    var CrowdLine: string:= TS2.First(HCrowd, '^.*implemented by:.*$');
    FRec.Add('T5 CAP CONTROL more implementors than the cap reports the truncation', TS2.Rx(CrowdLine, '\(\+\d+ more\)'), CrowdLine);
    FRec.Add('T5b CAP CONTROL the shown list really is capped', TS2.Cnt(CrowdLine, 'TCrowd\d') <= CAP, CrowdLine);
    var JWorker: string:= TS2.Hover(Fx, Db, 'uFix.IWorker', 'json');
    FRec.Add('T6 hover --format json carries the same fact as --format md', TS2.Rx(JWorker, 'TWorkerAlpha') and TS2.Rx(JWorker, 'implemented by'),
      TS2.Cut(JWorker));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2HoverInterfaceImplementorsTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2HoverInterfaceImplementorsTest.T1HoverInterfaceImplementorsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1HoverInterfaceImplementorsCheck', [
    'V the fixture index was built', 'V2 POSITIVE CONTROL the index knows TWorkerAlpha descends from IWorker',
    'P1 POSITIVE CONTROL hover resolves the interface symbol', 'T1 hover on an interface names its IMPLEMENTING CLASSES',
    'T2 the implementors appear under an Implemented-by label', 'T3 a DERIVED INTERFACE is reported separately, not as an implementation',
    'T3b the derived interface is NOT listed as an implementing class', 'T4 ABSENCE CONTROL an interface with NO implementor does not fabricate one',
    'T5 CAP CONTROL more implementors than the cap reports the truncation', 'T5b CAP CONTROL the shown list really is capped',
    'T6 hover --format json carries the same fact as --format md']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2HoverInterfaceImplementorsTest);

end.

unit DLT.V260xfp261.PureResult;

/// <summary>XFP26-3: discarded-effect-free-result says "the call does nothing" only when that holds for every method the
/// call can run. A call bound to a pure virtual method with an override that writes is silent, a stream or list method
/// whose result is ignored is silent, and a pure function -- plain, virtual without a writing override, or reached by
/// `inherited` -- still fires. enum-bare-read-scoped stays silent on the first segment of a unit-qualified call and on a class name, and
/// is-never-true stays silent on a descendant declared in the library index.</summary>
/// <remarks>The is-never-true check pins an answer the 2.5 engine already gives; the others were red on it.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The dropped-result, unit-head and ancestry checks.</summary>
  [TestFixture]
  [Category('v260xfp261')]
  TDLTV260PureResultTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, lints it once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per recorded check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260PureResultCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine,
  DLT.TwinKit;

const
  CPure  = 'discarded-effect-free-result';
  CEnum  = 'enum-bare-read-scoped';
  CNever = 'is-never-true';
  CIds: array[0..10] of string = (
    'both indexes exit 0',
    'NEG: a pure virtual method with an override that writes',
    'NEG: a grandchild override that writes',
    'NEG: a stream and a list method whose result is dropped',
    'PC: a dropped pure function result fires',
    'PC: a dropped pure virtual result without a writing override fires',
    'PC: an inherited call of the pure method fires',
    'NEG: the unit head of a qualified call is no enum value',
    'PC: a bare value of a scoped enum fires',
    'is-never-true: silent on a library descendant, fires on an unrelated class',
    'NEG: a class name that is also a scoped enum value, constructed or cast to');

  { the marker comment on each line is what the checks look the finding up by }
  CMain = '''
    unit uMain;
    interface
    uses
      System.Texts, Data.Rows;
    type
      TPlan = class
      protected
        FText: string;
      public
        function Describe: string; virtual;
        function Kind: Integer; virtual;
        function Deep: Integer; virtual;
      end;
      TLoudPlan = class(TPlan)
      public
        function Describe: string; override;
        function Kind: Integer; override;
        procedure Run;
      end;
      TMidPlan = class(TPlan)
      public
        function Deep: Integer; override;
      end;
      TLowPlan = class(TMidPlan)
      public
        function Deep: Integer; override;
      end;
      TMyList = class
      private
        FCount: Integer;
      public
        function Add(const pText: string): Integer;
      end;
      TOther = class
      end;
    {$SCOPEDENUMS ON}
      THead = (System, Solo, TObject);
    {$SCOPEDENUMS OFF}
    function Twice(pValue: Integer): Integer;
    procedure Go(pPlan: TPlan; pList: TMyList; pStream: TMemStream);
    function Pick(pRow: TRowField): Boolean;
    function PickOther(pRow: TRowField): Boolean;
    implementation
    function TPlan.Describe: string;
    begin
      Result:= FText;
    end;
    function TPlan.Kind: Integer;
    begin
      Result:= 1;
    end;
    function TPlan.Deep: Integer;
    begin
      Result:= 1;
    end;
    function TLoudPlan.Describe: string;
    begin
      FText:= 'loud';
      Result:= FText;
    end;
    function TLoudPlan.Kind: Integer;
    begin
      Result:= 2;
    end;
    procedure TLoudPlan.Run;
    begin
      inherited Describe; // mark-inherited
    end;
    function TMidPlan.Deep: Integer;
    begin
      Result:= 2;
    end;
    function TLowPlan.Deep: Integer;
    begin
      FText:= 'low';
      Result:= 3;
    end;
    function TMyList.Add(const pText: string): Integer;
    begin
      Inc(FCount);
      Result:= FCount;
    end;
    function Twice(pValue: Integer): Integer;
    begin
      Result:= pValue * 2;
    end;
    procedure Go(pPlan: TPlan; pList: TMyList; pStream: TMemStream);
    var
      H: THead;
      Any: Pointer;
    begin
      pPlan.Describe; // mark-loud
      pPlan.Deep; // mark-deep
      pPlan.Kind; // mark-quiet
      Twice(3); // mark-twice
      pList.Add('x'); // mark-list
      pStream.Write(1); // mark-stream
      System.Texts.ShowText('x'); // mark-head
      H:= Solo; // mark-solo
      Any:= TObject.Create; // mark-create
      Any:= TObject(Any); // mark-cast
    end;
    function Pick(pRow: TRowField): Boolean;
    begin
      Result:= pRow is TBytesRowField; // mark-descendant
    end;
    function PickOther(pRow: TRowField): Boolean;
    begin
      Result:= pRow is TOther; // mark-unrelated
    end;
    end.
    ''';

  CTexts = '''
    unit System.Texts;
    interface
    type
      TMemStream = class
      private
        FSize: Integer;
      public
        function Write(pValue: Integer): Integer; virtual;
      end;
    procedure ShowText(const pText: string);
    implementation
    function TMemStream.Write(pValue: Integer): Integer;
    begin
      Inc(FSize, pValue);
      Result:= pValue;
    end;
    procedure ShowText(const pText: string);
    begin
    end;
    end.
    ''';

  CRows = '''
    unit Data.Rows;
    interface
    type
      TRowField = class
      end;
      TBinaryRowField = class(TRowField)
      end;
      TBytesRowField = class(TBinaryRowField)
      end;
    implementation
    end.
    ''';

{ the 1-based line of pMark in CMain }
function MarkLine(const pMark: string): Integer;
begin
  Result:= CMain.Substring(0, CMain.IndexOf('// ' + pMark)).CountChar(#10) + 1;
end;

procedure TDLTV260PureResultTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260xfp263');
  try
    Fx.Put('lib\System.Texts.pas', CTexts);
    Fx.Put('lib\Data.Rows.pas', CRows);
    Fx.Put('src\uMain.pas', CMain);
    var LibRc: Integer:= TTwinKit.Eng(Fx, ['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite')]).ExitCode;
    var SrcRc: Integer:= TTwinKit.Eng(Fx, ['index', Fx.P('src'), '--db', Fx.P('proj.sqlite'), '--library-db', Fx.P('lib.sqlite')]).ExitCode;
    FRec.Add(CIds[0], (LibRc = 0) and (SrcRc = 0), Format('library %d, project %d', [LibRc, SrcRc]));
    var Text: string:= TTwinKit.Eng(Fx, ['lint-all', '--db', Fx.P('proj.sqlite'), '--library-db', Fx.P('lib.sqlite'),
      '--rule', CPure + ',' + CEnum + ',' + CNever]).StdOut;
    var Fires: TFunc<string, string, Boolean>:=
      function(pRule, pMark: string): Boolean
      begin
        Result:= False;
        for var L: string in Text.Split([#10]) do
          if L.Contains(pRule) and L.Contains(Format('uMain.pas:%d:', [MarkLine(pMark)])) then Exit(True);
      end;
    FRec.Add(CIds[1], not Fires(CPure, 'mark-loud'), Text);
    FRec.Add(CIds[2], not Fires(CPure, 'mark-deep'), Text);
    FRec.Add(CIds[3], not Fires(CPure, 'mark-list') and not Fires(CPure, 'mark-stream'), Text);
    FRec.Add(CIds[4], Fires(CPure, 'mark-twice'), Text);
    FRec.Add(CIds[5], Fires(CPure, 'mark-quiet'), Text);
    FRec.Add(CIds[6], Fires(CPure, 'mark-inherited'), Text);
    FRec.Add(CIds[7], not Fires(CEnum, 'mark-head'), Text);
    FRec.Add(CIds[8], Fires(CEnum, 'mark-solo'), Text);
    FRec.Add(CIds[9], not Fires(CNever, 'mark-descendant') and Fires(CNever, 'mark-unrelated'), Text);
    FRec.Add(CIds[10], not Fires(CEnum, 'mark-create') and not Fires(CEnum, 'mark-cast'), Text);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260PureResultTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260PureResultTest.V260PureResultCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260PureResultCheck', CIds);
  TDUnitX.RegisterTestFixture(TDLTV260PureResultTest);

end.

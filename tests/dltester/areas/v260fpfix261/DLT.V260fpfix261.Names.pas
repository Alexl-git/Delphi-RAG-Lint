unit DLT.V260fpfix261.Names;

/// <summary>2.6 FPFIX26-1: false shapes of the naming rules, each beside controls that must stay reported.
/// param-name-prefix accepts prefix + underscore + name (p_Code); type-name-prefix is silent on a class that already
/// wears the class prefix when its ancestor is in no index, unless that ancestor is itself named like an exception;
/// local-field-prefix does not read a two-letter abbreviation (FS) as prefix plus name; no naming rule asks for a
/// rename in a type library import unit; property-accessor-name is silent when BOTH accessors put the same letter in
/// front of the property name (GetZNAME, SetZNAME) while the class's ancestry leaves the indexes. A Z in the getter
/// alone shows that the plain name was free, so it is reported.</summary>
/// <remarks>Spawned engine: a fixture library and a fixture project are indexed, then lint-all runs with the five
/// rules. A declaration is found by its `// <id>` mark. Category v260fpfix261.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The narrowed naming shapes, with positive controls.</summary>
  [TestFixture]
  [Category('v260fpfix261')]
  TDLTV260fpfix261NamesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixtures and runs the rules once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260fpfix261Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T3s1.Common,
  DLT.T4cs5.Common;

const
  RULES = 'param-name-prefix,type-name-prefix,local-field-prefix,const-casing,property-accessor-name';

  { marks in the fixtures: the first SILENT_COUNT must be silent, the rest must fire }
  SILENT_COUNT = 17;
  IDS: array[0..38] of string = ('par_p_under', 'par_p_under_lower', 'par_a_under', 'typ_t_gap', 'typ_t_generic_gap',
    'loc_two_letters', 'loc_two_digits', 'tlb_const', 'tlb_type', 'tlb_param', 'hdr_const', 'hdr_type',
    'acc_gap_get', 'acc_gap_set', 'acc_gap_indirect', 'acc_virtual', 'acc_exact',
    'par_bare', 'par_under_only', 'par_field_under', 'par_upper_p',
    'typ_plain', 'typ_e_known', 'typ_bare_gap', 'typ_t_exception_gap',
    'loc_name', 'loc_acronym', 'loc_param',
    'const_plain', 'typ_words', 'hdr_quoted',
    'acc_gap_getter_only', 'acc_gap_read_only', 'acc_gap_two_letters', 'acc_gap_other_verb', 'acc_gap_word_infix', 'acc_known', 'acc_no_ancestor', 'acc_gap_interface_only');

  LIB_BASE = '''
    unit FixLib;
    interface
    type
      TObject = class
      end;
      Exception = class(TObject)
      end;
      EDatabaseError = class(Exception)
      end;
      TLibComp = class(TObject)
      private
        FName: string;
      protected
        procedure SetName(const pValue: string); virtual;
      end;
    implementation
    procedure TLibComp.SetName(const pValue: string);
    begin
      FName := pValue;
    end;
    end.
    ''';

  FX_NAMES = '''
    unit FixNames;
    interface
    uses
      FixLib;
    const
      MY_const = 1; // const_plain
    type
      TKnown = class(TObject)
        procedure A1(const p_CodeLetter: string); // par_p_under
        procedure A2(const p_prop: string); // par_p_under_lower
        procedure A3(const A_Code: string); // par_a_under
        procedure A4(const Count: Integer); // par_bare
        procedure A5(const p_: Integer); // par_under_only
        procedure A6(const f_UpperTol: Double); // par_field_under
        procedure A7(const P_Code: string); // par_upper_p
      end;
      TmcPart = class(TVendorBase) // typ_t_gap
      end;
      TmcGenPart = class(TVendorList<Integer>) // typ_t_generic_gap
      end;
      MyList = class(TObject) // typ_plain
      end;
      KeyFailure = class(EDatabaseError) // typ_e_known
      end;
      VendorPart = class(TVendorBase) // typ_bare_gap
      end;
      TVendorFailure = class(EVendorBase) // typ_t_exception_gap
      end;
      MY_type = class // typ_words
      end;
    implementation
    procedure TKnown.A1(const p_CodeLetter: string);
    var
      FS: Double; // loc_two_letters
      F2: Double; // loc_two_digits
      FName: string; // loc_name
      FID: Integer; // loc_acronym
      pSrc: Integer; // loc_param
    begin
      FS := 0; F2 := FS; FName := ''; FID := 1; pSrc := FID;
    end;
    procedure TKnown.A2(const p_prop: string);
    begin
    end;
    procedure TKnown.A3(const A_Code: string);
    begin
    end;
    procedure TKnown.A4(const Count: Integer);
    begin
    end;
    procedure TKnown.A5(const p_: Integer);
    begin
    end;
    procedure TKnown.A6(const f_UpperTol: Double);
    begin
    end;
    procedure TKnown.A7(const P_Code: string);
    begin
    end;
    end.
    ''';

  FX_TLB = '''
    unit FixAuto_TLB;
    interface
    const
      Auto_kind_One = 1; // tlb_const
    type
      CoAuto = class // tlb_type
        class function Remote(const MachineName: string): Integer; // tlb_param
      end;
    implementation
    class function CoAuto.Remote(const MachineName: string): Integer;
    begin
      Result := Length(MachineName);
    end;
    end.
    ''';

  { an import saved under another file name: only the importer's header says what it is }
  FX_HEADER = '''
    unit FixImport;
    // ************************************************************************ //
    // WARNING
    // -------
    // The types declared in this file were generated from data read from a
    // Type Library. If this type library is explicitly or indirectly (via
    // another type library referring to this type library) re-imported, the
    // contents of this file will be regenerated.
    // ************************************************************************ //
    interface
    const
      Imp_kind_One = 1; // hdr_const
    type
      CoImport = class // hdr_type
      end;
    implementation
    end.
    ''';

  { hand-written: it only quotes the header, below its interface }
  FX_QUOTED = '''
    unit FixQuoted;
    interface
    // Reads units whose types were generated from data read from a
    // Type Library. If the text is missing the unit is hand-written.
    type
      Quoted = class // hdr_quoted
      end;
    implementation
    end.
    ''';

  FX_ACC = '''
    unit FixAcc;
    interface
    uses
      FixLib;
    type
      TGapRow = class(TVendorRow<Integer>, IUnknownRow)
      private
        FNAME: string;
        function GetZNAME: string;
        procedure SetZNAME(const pValue: string);
        function GetZLSL: string;
        procedure SetLSL(const pValue: string);
        function GetZKIND: string;
        function GetZMODE: string;
        procedure SetXMODE(const pValue: string);
        function FetchCOUNT: Integer;
        function GetRowTITLE: string;
        function GetSIZE: Integer;
      public
        property NAME: string
          read GetZNAME // acc_gap_get
          write SetZNAME; // acc_gap_set
        property LSL: string
          read GetZLSL // acc_gap_getter_only
          write SetLSL;
        property KIND: string
          read GetZKIND; // acc_gap_read_only
        property MODE: string
          read GetZMODE // acc_gap_two_letters
          write SetXMODE;
        property COUNT: Integer
          read FetchCOUNT; // acc_gap_other_verb
        property TITLE: string
          read GetRowTITLE; // acc_gap_word_infix
        property SIZE: Integer
          read GetSIZE; // acc_exact
      end;
      TGapMid = class(TGapRow)
      end;
      TGapLeaf = class(TGapMid)
      private
        function GetZCODE: string;
        procedure SetZCODE(const pValue: string);
      public
        property CODE: string
          read GetZCODE // acc_gap_indirect
          write SetZCODE;
      end;
      TNamedRow = class(TLibComp)
      private
        function GetZNAME: string;
        function GetZCODE: string;
        procedure SetZCODE(const pValue: string);
      public
        property NAME: string
          read GetZNAME; // acc_virtual
        property CODE: string
          read GetZCODE // acc_known
          write SetZCODE;
      end;
      TPlainRow = class
      private
        function GetZCODE: string;
      public
        property CODE: string
          read GetZCODE; // acc_no_ancestor
      end;
      TIntfRow = class(TObject, IUnknownRow)
      private
        function GetZCODE: string;
        procedure SetZCODE(const pValue: string);
      public
        property CODE: string
          read GetZCODE // acc_gap_interface_only
          write SetZCODE;
      end;
    implementation
    end.
    ''';

procedure TDLTV260fpfix261NamesTest.SetupFixture;
const
  UNITS: array[0..4] of string = ('FixNames', 'FixAuto_TLB', 'FixImport', 'FixQuoted', 'FixAcc');
  SOURCES: array[0..4] of string = (FX_NAMES, FX_TLB, FX_HEADER, FX_QUOTED, FX_ACC);
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260fpfix261');
  try
    Fx.Put('lib\FixLib.pas', LIB_BASE);
    for var U: Integer:= 0 to High(UNITS) do
      Fx.Put('proj\' + UNITS[U] + '.pas', SOURCES[U]);
    var Lib: string:= Fx.P('lib.sqlite');
    var Db: string:= Fx.P('proj.sqlite');
    S5Go(Fx, Fx.Work, ['index', Fx.P('lib'), '--db', Lib]);
    S5Go(Fx, Fx.Work, ['index', Fx.P('proj'), '--db', Db, '--library-db', Lib]);
    var Finds: TArray<TTwinFind>:= TT3.Finds(Fx, ['lint-all', '--db', Db, '--library-db', Lib, '--rule', RULES]);
    for var I: Integer:= 0 to High(IDS) do
    begin
      var Found: Boolean:= False;
      var Hits: string:= '';
      for var U: Integer:= 0 to High(UNITS) do
      begin
        var Lines: TArray<string>:= SOURCES[U].Replace(#13, '').Split([#10]);
        for var L: Integer:= 0 to High(Lines) do
        begin
          if not Lines[L].EndsWith('// ' + IDS[I]) then Continue;
          Found:= True;
          for var F: TTwinFind in Finds do
            if SameText(F.FileName, UNITS[U] + '.pas') and (F.Line = L + 1) then
              Hits:= Hits + F.Rule + ': ' + F.Msg + '; ';
        end;
      end;
      FRec.Add(IDS[I], Found and ((Hits <> '') = (I >= SILENT_COUNT)), 'mark found: ' + BoolToStr(Found, True) + ' hits: ' + Hits);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260fpfix261NamesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260fpfix261NamesTest.V260fpfix261Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260fpfix261Check', IDS);
  TDUnitX.RegisterTestFixture(TDLTV260fpfix261NamesTest);

end.
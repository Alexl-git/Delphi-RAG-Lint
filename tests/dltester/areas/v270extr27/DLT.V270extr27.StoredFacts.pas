unit DLT.V270extr27.StoredFacts;

/// <summary>2.7 EXTR27: stored facts. (1) A write through a pointer that New / GetMem has just set is a write of
/// the routine's own memory. (2) Text of an inactive conditional branch, an asm block above all, says nothing about a
/// routine. (3) A for variable left undefined by its loop is still read when Continue, Break or Exit jumps over the
/// write that follows. (4) A `with` target whose declared type is an alias opens the scope of the aliased type, one of an inline record type its fields.
/// (5) A bare call through a field, variable or parameter of procedural type is a read of it, without a call edge.
/// (6) The text of a multi-line string is no code of the routine. (7) BoolToStr fills public lists with the
/// true / false words on first use; a call that cannot ask for the words does not. (8) A member typed by a type parameter of its class has, at
/// a reference, the type argument of the receiver. (9) A routine that calls what a procedural field, property, variable or
/// parameter holds is never effect-free. (10) Nor is one that calls what an expression yields: an array element, a call
/// result, a cast, a pointer target. (11) A local declared `absolute` on another variable is that variable for writes.</summary>
/// <remarks>Category v270extr27. Every positive check has a control of the other direction.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Stored effect summaries, index facts and with-scope bindings of one small project.</summary>
  [TestFixture]
  [Category('v270extr27')]
  TDLTV270extr27StoredFactsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture and reads the facts once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V270extr27Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  DLT.T2f1.Common;

const
  { routine, wanted effect summary: '' = effect-free, 'p0' = holds p0, '-' = anything but effect-free }
  CT_EFFECTS: array[0..14] of array[0..1] of string = (
    ('LNew', ''),
    ('LNewElse', ''),
    ('LNewSub', ''),
    ('WNewNested', '-'),
    ('LGetMem', ''),
    ('WNewReassigned', 'p0'),
    ('WNewBranch', 'p0'),
    ('WNewBefore', 'p0'),
    ('WNewInner', '-'),
    ('WNewArray', '-'),
    ('LAsmInactive', ''),
    ('LWithInactive', ''),
    ('WAsmActive', '-'),
    ('WAfterLongDirective', 'p0'),
    ('WElseBranch', 'p0'));
  { routine, whether its result is promised to be at least 0 }
  CT_LEAST: array[0..11] of array[0..1] of string = (
    ('OkPlain', '1'),
    ('BadContinue', ''),
    ('BadContinueRepeat', ''),
    ('BadBreak', ''),
    ('BadExit', ''),
    ('BadNestedBlock', ''),
    ('OkContinueAfter', '1'),
    ('OkContinueInner', '1'),
    ('OkBreakInner', '1'),
    ('OkBreakUnread', '1'),
    ('OkExit', '1'),
    ('OkWriteThenJump', '1'));
  { check id, routine the reference stands in, name, wanted target ('' = unbound) }
  CT_BINDS: array[0..17] of array[0..3] of string = (
    ('with_alias_outer_method', 'THost.ViaAlias', 'Circle', 'FxUse.THost.Circle'),
    ('with_alias_field', 'THost.ViaAlias', 'R', 'FxTypes.TBox.R'),
    ('with_alias_shadow', 'THost.Shadowed', 'Grow', 'FxTypes.TBox.Grow'),
    ('with_alias_chain', 'THost.ViaChain', 'Circle', 'FxUse.THost.Circle'),
    ('with_alias_chain_field', 'THost.ViaChain', 'R', 'FxTypes.TBox.R'),
    ('with_alias_distinct', 'THost.ViaDistinct', 'Circle', 'FxUse.THost.Circle'),
    ('with_alias_class', 'THost.ViaClass', 'Ping', 'FxTypes.TThing.Ping'),
    ('with_alias_class_outer', 'THost.ViaClass', 'Circle', 'FxUse.THost.Circle'),
    ('with_alias_cast', 'THost.ViaCast', 'Ping', 'FxTypes.TThing.Ping'),
    ('with_alias_step', 'THost.ViaStep', 'R', 'FxTypes.TBox.R'),
    ('with_alias_step_outer', 'THost.ViaStep', 'Circle', 'FxUse.THost.Circle'),
    ('with_alias_generic', 'THost.ViaGeneric', 'Put', 'FxTypes.TBag.Put'),
    ('with_direct_control', 'THost.Direct', 'Circle', 'FxUse.THost.Circle'),
    ('with_inline_record', 'THost.InlineRecord', 'Circle', 'FxUse.THost.Circle'),
    ('with_inline_record_field', 'THost.InlineRecord', 'R', 'FxUse.THost.FInline.R'),
    ('with_alias_unknown', 'THost.Unknown', 'Circle', ''),
    ('with_alias_loop', 'THost.Looped', 'Circle', ''),
    ('with_alias_unknown_base', 'THost.OpenClass', 'Circle', ''));
  CT_EFFECT_UNIT = '''
    unit FxEffect;

    interface

    type
      PInt = ^Integer;
      PText = ^string;
      PNode = ^TNode;
      TNode = record
        V: Integer;
        Next: PNode;
      end;
      TInts = array of Integer;
      PInts = ^TInts;

    implementation

    var
      GText: string;
      GEmpty: PText = @GText;

    function LNew(N: Integer): PInt;
    begin
      New(Result);
      Result^:= N;
    end;

    function LNewElse(const S: string): PText;
    begin
      if S = '' then Result:= GEmpty else
      begin
        New(Result);
        Result^:= S;
      end;
    end;

    function LNewSub(N: Integer): PInt;
    var
      P: PInt;
    begin
      New(P);
      P^:= N;
      Result:= P;
    end;

    function LGetMem(N: Integer): PByte;
    begin
      GetMem(Result, N);
      Result[0]:= 1;
      Result^:= 2;
    end;

    function WNewReassigned(P: PInt): PInt;
    begin
      New(Result);
      Result:= P;
      Result^:= 1;
    end;

    function WNewBranch(P: PInt; N: Integer): PInt;
    begin
      Result:= P;
      if N > 1 then
      begin
        New(Result);
        Result^:= 2;
      end;
      Result^:= 1;
    end;

    function WNewBefore(P: PInt): PInt;
    begin
      Result:= P;
      Result^:= 1;
      New(Result);
    end;

    function WNewInner(P: PNode): PNode;
    begin
      New(Result);
      Result^.Next:= P;
      PInt(Result^.Next)^:= 1;
    end;

    function WNewArray(const A: TInts): PInts;
    begin
      New(Result);
      Result^:= A;
      Result^[0]:= 1;
    end;

    function WNewNested(P: PInt): Integer;
    var
      L: PInt;

      procedure Swing;
      begin
        L:= P;
      end;

    begin
      New(L);
      Swing;
      L^:= 1;
      Result:= 0;
    end;

    function LAsmInactive(N: Integer): Integer;
    {$IFDEF DRAGLINT_NEVER_DEFINED}
    asm
      mov eax, 1
    end;
    {$ELSE}
    begin
      Result:= N + 1;
    end;
    {$ENDIF}

    function LWithInactive(N: Integer): Integer;
    var
      R: TNode;
    begin
      R.V:= N;
      {$IFDEF DRAGLINT_NEVER_DEFINED}
      with R do V:= 2;
      {$ENDIF}
      Result:= R.V;
    end;

    function WAsmActive(N: Integer): Integer;
    {$IFNDEF DRAGLINT_NEVER_DEFINED}
    asm
      mov eax, 1
    end;
    {$ELSE}
    begin
      Result:= N + 1;
    end;
    {$ENDIF}

    function WAfterLongDirective(P: PInt): Integer;
    begin
      Result:= 0;
      {$IFDEF DRAGLINT_NEVER_DEFINED the directive
        ends on its second line }
      Result:= 1;
      {$ENDIF}
      P^:= 1;
    end;

    function WElseBranch(P: PInt): Integer;
    begin
      Result:= 0;
      {$IFDEF DRAGLINT_NEVER_DEFINED}
      Result:= 1;
      {$ELSE}
      P^:= 1;
      {$ENDIF}
    end;

    end.
    ''';
  CT_LOOP_UNIT = '''
    unit FxLoop;

    interface

    implementation

    var
      GCount: Integer;

    procedure Touch;
    begin
      GCount:= GCount + 1;
    end;

    function OkPlain(N: Integer): Integer;
    var
      i, K: Integer;
    begin
      Result:= 0;
      i:= 0;
      for K:= 0 to N do
      begin
        Result:= i;
        for i:= 0 to 5 do Touch;
        i:= 0;
      end;
    end;

    function BadContinue(N: Integer): Integer;
    var
      i, K: Integer;
    begin
      Result:= 0;
      i:= 0;
      for K:= 0 to N do
      begin
        Result:= i;
        for i:= 0 to 5 do Touch;
        if K = 3 then Continue;
        i:= 0;
      end;
    end;

    function BadContinueRepeat(N: Integer): Integer;
    var
      i: Integer;
    begin
      Result:= 0;
      repeat
        for i:= 0 to 5 do Touch;
        if GCount = 3 then Continue;
        i:= 0;
      until Pred(i) < N;
      i:= 1;
      Result:= i;
    end;

    function BadBreak(N: Integer): Integer;
    var
      i, K: Integer;
    begin
      i:= 0;
      for K:= 0 to N do
      begin
        for i:= 0 to 5 do Touch;
        if K = 3 then Break;
        i:= 0;
      end;
      Result:= i;
    end;

    function BadExit(N: Integer): Integer;
    var
      i: Integer;
    begin
      Result:= 0;
      i:= 0;
      try
        for i:= 0 to 5 do Touch;
        if N = 3 then Exit;
        i:= 0;
      finally
        Result:= i;
      end;
    end;

    function BadNestedBlock(N: Integer): Integer;
    var
      i, K: Integer;
    begin
      Result:= 0;
      i:= 0;
      for K:= 0 to N do
      begin
        Result:= i;
        if K > 1 then
        begin
          for i:= 0 to 5 do Touch;
          if K = 3 then
          begin
            Touch;
            Continue;
          end;
        end;
        i:= 0;
      end;
    end;

    function OkContinueAfter(N: Integer): Integer;
    var
      i, K: Integer;
    begin
      Result:= 0;
      i:= 0;
      for K:= 0 to N do
      begin
        Result:= i;
        for i:= 0 to 5 do Touch;
        i:= 0;
        if K = 3 then Continue;
        Touch;
      end;
    end;

    function OkContinueInner(N: Integer): Integer;
    var
      i, K, M: Integer;
    begin
      Result:= 0;
      i:= 0;
      for K:= 0 to N do
      begin
        Result:= i;
        for i:= 0 to 5 do Touch;
        for M:= 0 to 5 do
        begin
          if M = 3 then Continue;
          Touch;
        end;
        i:= 0;
      end;
    end;

    function OkBreakInner(N: Integer): Integer;
    var
      i, K, M: Integer;
    begin
      Result:= 0;
      i:= 0;
      for K:= 0 to N do
      begin
        Result:= i;
        for i:= 0 to 5 do Touch;
        for M:= 0 to 5 do
          if M = 3 then Break;
        i:= 0;
      end;
    end;

    function OkBreakUnread(N: Integer): Integer;
    var
      i, K: Integer;
    begin
      Result:= 0;
      for K:= 0 to N do
      begin
        for i:= 0 to 5 do Touch;
        if K = 3 then Break;
        i:= 0;
        Result:= i;
      end;
    end;

    function OkExit(N: Integer): Integer;
    var
      i: Integer;
    begin
      Result:= 0;
      i:= 0;
      try
        for i:= 0 to 5 do Touch;
        if N = 3 then Exit;
        i:= 0;
        Result:= i;
      finally
        Touch;
      end;
    end;

    function OkWriteThenJump(N: Integer): Integer;
    var
      i, K: Integer;
    begin
      Result:= 0;
      i:= 0;
      for K:= 0 to N do
      begin
        Result:= i;
        for i:= 0 to 5 do Touch;
        if K = 3 then
        begin
          i:= 0;
          Continue;
        end;
        i:= 0;
      end;
    end;

    end.
    ''';
  CT_TYPES_UNIT = '''
    unit FxTypes;

    interface

    type
      TBox = record
        L, R: Integer;
        function Width: Integer;
        procedure Grow(A: Integer);
      end;
      TThing = class
      public
        procedure Ping;
      end;
      TBag<T> = class
      public
        procedure Put(const AItem: T);
      end;

    implementation

    function TBox.Width: Integer;
    begin
      Result:= R - L;
    end;

    procedure TBox.Grow(A: Integer);
    begin
      R:= R + A;
    end;

    procedure TThing.Ping;
    begin
    end;

    procedure TBag<T>.Put(const AItem: T);
    begin
    end;

    end.
    ''';
  CT_ALIAS_UNIT = '''
    unit FxAlias;

    interface

    uses
      FxTypes, NoSuchUnit;

    type
      TBox = FxTypes.TBox;
      TBoxTwo = TBox;
      TBoxOwn = type FxTypes.TBox;
      TThingRef = FxTypes.TThing;
      TIntBag = FxTypes.TBag<Integer>;
      TLost = NoSuchUnit.TLostThing;
      TLoopA = TLoopB;
      TLoopB = TLoopA;
      TOpenThing = class(TLostThing)
      end;
      TOpenRef = TOpenThing;
      THolder = record
        Box: TBox;
      end;
      THolderRef = THolder;

    implementation

    end.
    ''';
  CT_USE_UNIT = '''
    unit FxUse;

    interface

    uses
      FxTypes, FxAlias;

    type
      THost = class
      private
        FBox: TBox;
        FTwo: TBoxTwo;
        FOwn: TBoxOwn;
        FThing: TThingRef;
        FBag: TIntBag;
        FLost: TLost;
        FLoop: TLoopA;
        FOpen: TOpenRef;
        FHolder: THolderRef;
        FInline: record L, R: Integer; end;
        FPlain: FxTypes.TBox;
      public
        procedure Circle(A, B: Integer);
        procedure Grow(A: Integer);
        procedure ViaAlias;
        procedure Shadowed;
        procedure ViaChain;
        procedure ViaDistinct;
        procedure ViaClass;
        procedure ViaCast(O: TObject);
        procedure ViaStep;
        procedure ViaGeneric;
        procedure Direct;
        procedure InlineRecord;
        procedure Unknown;
        procedure Looped;
        procedure OpenClass;
      end;

    implementation

    procedure THost.Circle(A, B: Integer);
    begin
    end;

    procedure THost.Grow(A: Integer);
    begin
    end;

    procedure THost.ViaAlias;
    begin
      with FBox do Circle(R, 1);
    end;

    procedure THost.Shadowed;
    begin
      with FBox do Grow(1);
    end;

    procedure THost.ViaChain;
    begin
      with FTwo do Circle(R, 1);
    end;

    procedure THost.ViaDistinct;
    begin
      with FOwn do Circle(1, 1);
    end;

    procedure THost.ViaClass;
    begin
      with FThing do
      begin
        Ping;
        Circle(1, 1);
      end;
    end;

    procedure THost.ViaCast(O: TObject);
    begin
      with TThingRef(O) do Ping;
    end;

    procedure THost.ViaStep;
    begin
      with FHolder.Box do Circle(R, 1);
    end;

    procedure THost.ViaGeneric;
    begin
      with FBag do Put(1);
    end;

    procedure THost.Direct;
    begin
      with FPlain do Circle(R, 1);
    end;

    procedure THost.InlineRecord;
    begin
      with FInline do Circle(R, 1);
    end;

    procedure THost.Unknown;
    begin
      with FLost do Circle(1, 1);
    end;

    procedure THost.Looped;
    begin
      with FLoop do Circle(1, 1);
    end;

    procedure THost.OpenClass;
    begin
      with FOpen do Circle(1, 1);
    end;

    end.
    ''';

const
  { check id, routine, name, wanted 'kind:mode:edges' rows in order of kind }
  CT_CALLS: array[0..6] of array[0..3] of string = (
    ('call_field', 'TUser.ViaField', 'FWants', 'call:read:0'),
    ('call_param', 'TUser.ViaParam', 'AWants', 'call:read:0'),
    ('call_var', 'TUser.ViaVar', 'GWants', 'call:read:0'),
    ('call_local', 'TUser.ViaLocal', 'LWants', 'call:read:0 write::0'),
    ('call_other', 'TUser.ViaOther', 'FWants', 'call::0 member-access:read:0'),
    ('call_method', 'TUser.ViaMethod', 'Plain', 'call::1'),
    ('call_unknown', 'TUser.ViaUnknown', 'Lost', 'call::0'));
  CT_BASE_UNIT = '''
    unit FxBase;
    interface
    type
      TWants = function(A: Integer): Boolean of object;
      TBase = class
      public
        FWants: TWants;
        function Plain(A: Integer): Boolean;
      end;
    var
      GWants: function(A: Integer): Boolean;
    implementation
    function TBase.Plain(A: Integer): Boolean;
    begin
      Result:= A > 1;
    end;
    end.
    ''';
  { the field is a method now; the unit that calls it is unchanged }
  CT_BASE_LATER = '''
    unit FxBase;
    interface
    type
      TWants = function(A: Integer): Boolean of object;
      TBase = class
      public
        function FWants(A: Integer): Boolean;
        function Plain(A: Integer): Boolean;
      end;
    var
      GWants: function(A: Integer): Boolean;
    implementation
    function TBase.FWants(A: Integer): Boolean;
    begin
      Result:= A > 2;
    end;
    function TBase.Plain(A: Integer): Boolean;
    begin
      Result:= A > 1;
    end;
    end.
    ''';
  CT_USER_UNIT = '''
    unit FxUser;
    interface
    uses FxBase;
    type
      TUser = class(TBase)
        function ViaField: Boolean;
        function ViaParam(AWants: TWants): Boolean;
        function ViaVar: Boolean;
        function ViaLocal: Boolean;
        function ViaOther(AOther: TBase): Boolean;
        function ViaMethod: Boolean;
        function ViaUnknown: Boolean;
      end;
    implementation
    function TUser.ViaField: Boolean;
    begin
      Result:= FWants(1);
    end;
    function TUser.ViaParam(AWants: TWants): Boolean;
    begin
      Result:= AWants(1);
    end;
    function TUser.ViaVar: Boolean;
    begin
      Result:= GWants(1);
    end;
    function TUser.ViaLocal: Boolean;
    var
      LWants: TWants;
    begin
      LWants:= Plain;
      Result:= LWants(1);
    end;
    function TUser.ViaOther(AOther: TBase): Boolean;
    begin
      Result:= AOther.FWants(1);
    end;
    function TUser.ViaMethod: Boolean;
    begin
      Result:= Plain(1);
    end;
    function TUser.ViaUnknown: Boolean;
    begin
      Result:= Lost(1);
    end;
    end.
    ''';

function CallRows(AFx: TC4Fx; const ADb, ARoutine, AName: string): string;
begin
  Result:= string.Join(' ', TT2f.Col0(AFx, ADb,
    'select r.kind || '':'' || ifnull(r.access_mode, '''') || '':'' || (select count(*) from call_edges c where c.ref_id = r.id) ' +
    'from refs r join symbols e on e.id = r.enclosing_symbol_id where e.qualified_name = ''FxUser.' + ARoutine +
    ''' and r.name_text = ''' + AName + ''' order by r.kind'));
end;

procedure ReadCalls(ARec: TC4Rec; AFx: TC4Fx; const ADb: string);
begin
  for var I: Integer:= Low(CT_CALLS) to High(CT_CALLS) do
  begin
    var Got: string:= CallRows(AFx, ADb, CT_CALLS[I][1], CT_CALLS[I][2]);
    ARec.Add(CT_CALLS[I][0], Got = CT_CALLS[I][3], Got);
  end;
end;

const
  { check id, qualified routine, effect-free? }
  CT_PURE: array[0..52] of array[0..2] of string = (
    ('text_block_with', 'FxText.WithText', '1'),
    ('text_block_asm', 'FxText.AsmText', '1'),
    ('text_block_after', 'FxText.WriteAfter', '0'),
    ('words_left_out', 'FxText.Words', '1'),
    ('words_false', 'FxText.WordsFalse', '1'),
    ('words_true', 'FxText.WordsTrue', '0'),
    ('words_variable', 'FxText.WordsAsked', '0'),
    ('words_itself', 'System.SysUtils.BoolToStr', '0'),
    ('words_fill', 'System.SysUtils.VerifyBoolStrArray', '0'),
    ('words_other_unit', 'FxText.OtherWords', '0'),
    ('proc_field', 'FxProc.TRunner.FieldCall', '0'),
    ('proc_field_if', 'FxProc.TRunner.FieldCallInIf', '0'),
    ('proc_field_bare', 'FxProc.TRunner.FieldNoParens', '0'),
    ('proc_property', 'FxProc.TRunner.PropCall', '0'),
    ('proc_record', 'FxProc.TRunner.RecordFieldCall', '0'),
    ('proc_other_object', 'FxProc.TRunner.OtherCall', '0'),
    ('proc_param', 'FxProc.ParamCall', '0'),
    ('proc_local', 'FxProc.LocalCall', '0'),
    ('proc_global', 'FxProc.GlobalCall', '0'),
    ('proc_reference', 'FxProc.FillCall', '0'),
    ('proc_not_called', 'FxProc.TRunner.IsSet', '1'),
    ('call_element', 'FxReach.ElementCall', '0'),
    ('call_element_bare', 'FxReach.ElementBare', '0'),
    ('call_result', 'FxReach.ResultCall', '0'),
    ('call_cast', 'FxReach.CastCall', '0'),
    ('call_hard_cast', 'FxReach.HardCastCall', '0'),
    ('call_pointer', 'FxReach.PointerCall', '0'),
    ('call_nested', 'FxReach.NestedOnly', '1'),
    ('call_not_parens', 'FxReach.JustParens', '1'),
    ('call_not_element', 'FxReach.ReadElement', '1'),
    ('call_not_type', 'FxReach.ShortText', '1'),
    ('call_element_branch', 'FxReach.ElementBranch', '0'),
    ('call_element_else', 'FxReach.ElementElse', '0'),
    ('call_not_if_value', 'FxReach.IfValue', '1'),
    ('call_not_if_nested', 'FxReach.IfNested', '1'),
    ('call_not_if_argument', 'FxReach.IfArgument', '1'),
    ('abs_global', 'FxReach.AbsGlobal', '0'),
    ('abs_global_inc', 'FxReach.AbsGlobalInc', '0'),
    ('abs_global_fill', 'FxReach.AbsGlobalFill', '0'),
    ('abs_global_arg', 'FxReach.AbsGlobalArg', '0'),
    ('abs_global_element', 'FxReach.AbsGlobalElement', '0'),
    ('abs_global_member', 'FxReach.AbsGlobalMember', '0'),
    ('abs_unit_global', 'FxReach.AbsUnitGlobal', '0'),
    ('abs_twice', 'FxReach.AbsTwice', '0'),
    ('abs_field', 'FxReach.TOver.AbsField', '0'),
    ('abs_field_inc', 'FxReach.TOver.AbsFieldInc', '0'),
    ('abs_self_field', 'FxReach.TOver.AbsSelfField', '0'),
    ('abs_var_param', 'FxReach.AbsVarParam', '0'),
    ('abs_var_param_inc', 'FxReach.AbsVarParamInc', '0'),
    ('abs_own_local', 'FxReach.AbsOwnLocal', '1'),
    ('abs_value_param', 'FxReach.AbsValueParam', '1'),
    ('abs_result', 'FxReach.AbsResult', '1'),
    ('abs_read_only', 'FxReach.AbsReadOnly', '1'));
  CT_PROC_UNIT = '''
    unit FxProc;
    interface
    type
      TWant = function(AId: Integer): Boolean of object;
      TNote = procedure;
      TFill = reference to procedure(var A: Integer);
      THooks = record
        Want: TWant;
      end;
      TRunner = class
        FWants: TWant;
        FNote: TNote;
        FHooks: THooks;
        property Want: TWant read FWants;
        function FieldCall(AId: Integer): Boolean;
        function FieldCallInIf(AId: Integer): Boolean;
        function PropCall(AId: Integer): Boolean;
        procedure FieldNoParens;
        procedure RecordFieldCall(AId: Integer);
        procedure OtherCall(AOther: TRunner);
        function IsSet: Boolean;
      end;
    var
      GNote: TNote;
    procedure ParamCall(ANote: TNote);
    procedure LocalCall;
    procedure GlobalCall;
    procedure FillCall(const AFill: TFill);
    implementation
    function TRunner.FieldCall(AId: Integer): Boolean;
    begin
      Result:= FWants(AId);
    end;
    function TRunner.FieldCallInIf(AId: Integer): Boolean;
    begin
      Result:= False;
      if Assigned(FWants) and FWants(AId) then Result:= True;
    end;
    function TRunner.PropCall(AId: Integer): Boolean;
    begin
      Result:= Want(AId);
    end;
    procedure TRunner.FieldNoParens;
    begin
      FNote;
    end;
    procedure TRunner.RecordFieldCall(AId: Integer);
    begin
      FHooks.Want(AId);
    end;
    procedure TRunner.OtherCall(AOther: TRunner);
    begin
      AOther.FNote();
    end;
    function TRunner.IsSet: Boolean;
    begin
      Result:= Assigned(FNote);
    end;
    procedure ParamCall(ANote: TNote);
    begin
      ANote();
    end;
    procedure LocalCall;
    var
      N: TNote;
    begin
      N:= GNote;
      N();
    end;
    procedure GlobalCall;
    begin
      GNote();
    end;
    procedure FillCall(const AFill: TFill);
    var
      L: Integer;
    begin
      L:= 0;
      AFill(L);
    end;
    end.
    ''';
  CT_REACH_UNIT = '''
    unit FxReach;
    interface
    type
      TFunc = function(A: Integer): Integer;
      TNote = procedure;
      PNote = ^TNote;
      TPart = record
        Low: Word;
        High: Word;
      end;
      TOver = class
        FCount: Integer;
        procedure AbsField;
        procedure AbsFieldInc;
        procedure AbsSelfField;
      end;
    var
      GCount: Integer;
      GFunc: TFunc;
    procedure Bump(var A: Integer);
    function GetFunc: TFunc;
    function ElementCall(const AList: array of TFunc): Integer;
    procedure ElementBare(const AList: array of TNote);
    function ResultCall: Integer;
    function CastCall(A: Pointer): Integer;
    function HardCastCall(A: Pointer): Integer;
    procedure PointerCall(A: PNote);
    function NestedOnly: Integer;
    function JustParens(A, B: Integer): Integer;
    function ReadElement(const AList: array of Integer): Integer;
    function ShortText: Integer;
    procedure ElementBranch(const AList: array of TNote; A: Boolean);
    procedure ElementElse(const AList: array of TNote; A: Integer);
    function IfValue(const AList: array of Integer; A: Boolean): Integer;
    function IfNested(const AList: array of Integer; A: Integer): Integer;
    function IfArgument(const AList: array of Integer; A: Boolean): Integer;
    procedure AbsGlobal;
    procedure AbsGlobalInc;
    procedure AbsGlobalFill;
    procedure AbsGlobalArg;
    procedure AbsGlobalElement;
    procedure AbsGlobalMember;
    procedure AbsUnitGlobal;
    procedure AbsTwice;
    procedure AbsVarParam(var A: Integer);
    procedure AbsVarParamInc(var A: Integer);
    function AbsOwnLocal: Integer;
    function AbsValueParam(A: Integer): Integer;
    function AbsResult: Integer;
    function AbsReadOnly: Integer;
    implementation
    procedure Bump(var A: Integer);
    begin
      A:= A + 1;
    end;
    function GetFunc: TFunc;
    begin
      Result:= nil;
    end;
    function ElementCall(const AList: array of TFunc): Integer;
    begin
      Result:= AList[1](2);
    end;
    procedure ElementBare(const AList: array of TNote);
    begin
      AList[1];
    end;
    function ResultCall: Integer;
    begin
      Result:= GetFunc()(2);
    end;
    function CastCall(A: Pointer): Integer;
    begin
      Result:= (TFunc(A))(2);
    end;
    function HardCastCall(A: Pointer): Integer;
    begin
      Result:= TFunc(A)(2);
    end;
    procedure PointerCall(A: PNote);
    begin
      A^();
    end;
    function NestedOnly: Integer;
      procedure Inner(const AList: array of TNote);
      begin
        AList[0]();
      end;
    begin
      Result:= 1;
    end;
    function JustParens(A, B: Integer): Integer;
    const
      CPairs: array[0..1, 0..1] of Integer = ((1, 2), (3, 4));
    begin
      Result:= ((A + B) * (A - B)) + CPairs[0][1];
      if (A > B) and (B > 0) then Result:= (Result) - (A);
    end;
    function ReadElement(const AList: array of Integer): Integer;
    begin
      Result:= AList[0];
      if Result > 0 then Result:= -AList[1];
    end;
    function ShortText: Integer;
    var
      S: string[10];
      P: ^Integer;
    begin
      S:= '';
      P:= nil;
      Result:= Length(S);
    end;
    procedure ElementBranch(const AList: array of TNote; A: Boolean);
    begin
      if A then AList[1];
    end;
    procedure ElementElse(const AList: array of TNote; A: Integer);
    var
      N: Integer;
    begin
      if A = 1 then N:= 1
      else if A = 2 then N:= if A > 0 then 3 else 4
      else AList[0];
    end;
    function IfValue(const AList: array of Integer; A: Boolean): Integer;
    begin
      Result:= if A then AList[0] else AList[1];
    end;
    function IfNested(const AList: array of Integer; A: Integer): Integer;
    begin
      if A > 5 then Result:= 1
      else Result:= if A = 1 then AList[0] else if A = 2 then AList[1] else if A = 3 then 0 else AList[2];
    end;
    function IfArgument(const AList: array of Integer; A: Boolean): Integer;
    begin
      Result:= Abs(if A then AList[0] else AList[1]);
      if A then Exit(if Result > 0 then AList[1] else AList[0]);
    end;
    procedure AbsGlobal;
    var
      L: Integer absolute GCount;
    begin
      L:= 1;
    end;
    procedure AbsGlobalInc;
    var
      L: Integer absolute GCount;
    begin
      Inc(L);
    end;
    procedure AbsGlobalFill;
    var
      L: array[0..3] of Byte absolute GCount;
    begin
      FillChar(L, 4, 0);
    end;
    procedure AbsGlobalArg;
    var
      L: Integer absolute GCount;
    begin
      Bump(L);
    end;
    procedure AbsGlobalElement;
    var
      L: array[0..3] of Byte absolute GCount;
    begin
      L[0]:= 1;
    end;
    procedure AbsGlobalMember;
    var
      L: TPart absolute GCount;
    begin
      L.Low:= 1;
    end;
    procedure AbsUnitGlobal;
    var
      L: Integer absolute FxReach.GCount;
    begin
      L:= 1;
    end;
    procedure AbsTwice;
    var
      L: Integer absolute GCount;
      M: Integer absolute L;
    begin
      M:= 1;
    end;
    procedure TOver.AbsField;
    var
      L: Integer absolute FCount;
    begin
      L:= 1;
    end;
    procedure TOver.AbsFieldInc;
    var
      L: Integer absolute FCount;
    begin
      Inc(L);
    end;
    procedure TOver.AbsSelfField;
    var
      L: Integer absolute Self.FCount;
    begin
      L:= 1;
    end;
    procedure AbsVarParam(var A: Integer);
    var
      L: Integer absolute A;
    begin
      L:= 1;
    end;
    procedure AbsVarParamInc(var A: Integer);
    var
      L: Integer absolute A;
    begin
      Inc(L);
    end;
    function AbsOwnLocal: Integer;
    var
      N: Integer;
      L: array[0..3] of Byte absolute N;
    begin
      N:= 0;
      FillChar(L, 4, 1);
      L[0]:= 2;
      Result:= N;
    end;
    function AbsValueParam(A: Integer): Integer;
    var
      L: Integer absolute A;
    begin
      L:= L + 1;
      Inc(L);
      Result:= A;
    end;
    function AbsResult: Integer;
    var
      L: Integer absolute Result;
    begin
      L:= 1;
      Inc(L);
    end;
    function AbsReadOnly: Integer;
    var
      L: Integer absolute GCount;
    begin
      Result:= L + 1;
    end;
    end.
    ''';
  CT_SYSUTILS_UNIT = '''
    unit System.SysUtils;
    interface
    var
      TrueBoolStrs: array of string;
    function BoolToStr(B: Boolean; UseBoolStrs: Boolean = False): string;
    implementation
    procedure VerifyBoolStrArray;
    begin
      if Length(TrueBoolStrs) = 0 then
      begin
        SetLength(TrueBoolStrs, 1);
        TrueBoolStrs[0]:= 'True';
      end;
    end;
    function BoolToStr(B: Boolean; UseBoolStrs: Boolean = False): string;
    begin
      Result:= '0';
      if UseBoolStrs then
      begin
        VerifyBoolStrArray;
        Result:= TrueBoolStrs[0];
      end;
    end;
    end.
    ''';
  CT_OTHER_UNIT = '''
    unit FxOther;
    interface
    var
      Words: array of string;
    procedure VerifyBoolStrArray;
    implementation
    procedure VerifyBoolStrArray;
    begin
      if Length(Words) = 0 then
      begin
        SetLength(Words, 1);
        Words[0]:= 'True';
      end;
    end;
    end.
    ''';
  CT_TEXT_UNIT = '''''
    unit FxText;
    interface
    function WithText: string;
    function AsmText: string;
    function WriteAfter: string;
    function Words(B: Boolean): string;
    function WordsFalse(B: Boolean): string;
    function WordsTrue(B: Boolean): string;
    function WordsAsked(B, AWords: Boolean): string;
    function OtherWords: Integer;
    var
      GCount: Integer;
    implementation
    uses System.SysUtils, FxOther;
    function WithText: string;
    begin
      Result:= '''
        with GThing do
          Run;
        ''';
    end;
    function AsmText: string;
    begin
      Result:= '''
        asm
          nop
        end;
        ''';
    end;
    function WriteAfter: string;
    begin
      Result:= '''
        it's text
        ''';
      GCount:= 1;
    end;
    function Words(B: Boolean): string;
    begin
      Result:= BoolToStr(B);
    end;
    function WordsFalse(B: Boolean): string;
    begin
      Result:= BoolToStr(B, False);
    end;
    function WordsTrue(B: Boolean): string;
    begin
      Result:= BoolToStr(B, True);
    end;
    function WordsAsked(B, AWords: Boolean): string;
    begin
      Result:= BoolToStr(B, AWords);
    end;
    function OtherWords: Integer;
    begin
      FxOther.VerifyBoolStrArray;
      Result:= 1;
    end;
    end.
    ''''';

procedure ReadPure(ARec: TC4Rec; AFx: TC4Fx; const ADb: string);
begin
  for var I: Integer:= Low(CT_PURE) to High(CT_PURE) do
  begin
    var Got: string:= string.Join(' ', TT2f.Col0(AFx, ADb,
      'select f.effect_free || ''|'' || ifnull(f.effect_witness, '''') from symbol_facts f ' +
      'join symbols s on s.id = f.symbol_id where s.qualified_name = ''' + CT_PURE[I][1] + ''''));
    ARec.Add(CT_PURE[I][0], StartsStr(CT_PURE[I][2] + '|', Got), Got);
  end;
end;

const
  { check id, routine, name, wanted ref_types.type_qname }
  CT_MEMBERS: array[0..8] of array[0..3] of string = (
    ('member_arg_array', 'Use', 'Value', 'TArray'),
    ('member_arg_simple', 'Use', 'Key', 'string'),
    ('member_arg_project', 'UseItem', 'Value', 'FxGen.TItem'),
    ('member_arg_result', 'UseResult', 'First', 'FxGen.TItem'),
    ('member_arg_field', 'THolder.Use', 'Value', 'FxGen.TItem'),
    ('member_inside', 'TPairOf.Swap', 'Value', 'V'),
    ('member_plain', 'UsePlain', 'Count', 'Integer'),
    ('member_wrapped', 'UseWrapped', 'All', 'TArray'),
    ('member_other_param', 'TOuter.UseOther', 'Value', 'V'));
  CT_GEN_UNIT = '''
    unit FxGen;
    interface
    type
      TItem = class
        Name: string;
      end;
      TPairOf<K, V> = record
        Key: K;
        Value: V;
        Count: Integer;
        All: TArray<V>;
        function First: V;
        procedure Swap(const AOther: TPairOf<K, V>);
      end;
      THolder = class
        FPair: TPairOf<Integer, TItem>;
        procedure Use;
      end;
      TOuter<V> = class
        procedure UseOther(const APair: TPairOf<Integer, V>);
      end;
    implementation
    function TPairOf<K, V>.First: V;
    begin
      Result:= All[0];
    end;
    procedure TPairOf<K, V>.Swap(const AOther: TPairOf<K, V>);
    begin
      Value:= AOther.Value;
    end;
    procedure THolder.Use;
    begin
      if FPair.Value <> nil then Exit;
    end;
    procedure TOuter<V>.UseOther(const APair: TPairOf<Integer, V>);
    var
      L: V;
    begin
      L:= APair.Value;
    end;
    procedure Use(const APair: TPairOf<string, TArray<string>>);
    begin
      if APair.Value <> nil then Exit;
      if APair.Key = '' then Exit;
    end;
    procedure UseItem;
    var
      LPair: TPairOf<Integer, TItem>;
    begin
      if LPair.Value <> nil then Exit;
    end;
    procedure UseResult(const APair: TPairOf<Integer, TItem>);
    begin
      if APair.First <> nil then Exit;
    end;
    procedure UsePlain(const APair: TPairOf<Integer, TItem>);
    begin
      if APair.Count > 0 then Exit;
    end;
    procedure UseWrapped(const APair: TPairOf<Integer, TItem>);
    begin
      if APair.All <> nil then Exit;
    end;
    end.
    ''';

procedure ReadMembers(ARec: TC4Rec; AFx: TC4Fx; const ADb: string);
begin
  for var I: Integer:= Low(CT_MEMBERS) to High(CT_MEMBERS) do
  begin
    var Got: string:= string.Join(' ', TT2f.Col0(AFx, ADb,
      'select distinct t.type_qname from ref_types t join refs r on r.id = t.ref_id join symbols e on e.id = r.enclosing_symbol_id ' +
      'where r.receiver_text <> '''' and e.qualified_name = ''FxGen.' + CT_MEMBERS[I][1] + ''' and r.name_text = ''' + CT_MEMBERS[I][2] + ''''));
    ARec.Add(CT_MEMBERS[I][0], Got = CT_MEMBERS[I][3], Got);
  end;
end;

procedure ReadEffects(ARec: TC4Rec; AFx: TC4Fx; const ADb: string);
begin
  for var I: Integer:= Low(CT_EFFECTS) to High(CT_EFFECTS) do
  begin
    var Rows: TArray<string>:= TT2f.Col0(AFx, ADb,
      'select f.effect_free || ''|'' || ifnull(f.effect_summary, '''') || ''|'' || ifnull(f.effect_witness, '''') from symbol_facts f ' +
      'join symbols s on s.id = f.symbol_id where s.qualified_name = ''FxEffect.' + CT_EFFECTS[I][0] + '''');
    var Got: string:= if Length(Rows) = 1 then Rows[0] else IntToStr(Length(Rows)) + ' rows';
    var Parts: TArray<string>:= Got.Split(['|']);
    var Good: Boolean:= Length(Parts) = 3;
    if Good and (CT_EFFECTS[I][1] = '') then Good:= Parts[0] = '1'
    else if Good and (CT_EFFECTS[I][1] = '-') then Good:= Parts[0] = '0'
    else if Good then Good:= (Parts[0] = '0') and MatchStr(CT_EFFECTS[I][1], Parts[1].Split([',', ' ', ';']));
    ARec.Add('effect_' + CT_EFFECTS[I][0], Good, Got);
  end;
end;

procedure ReadLeast(ARec: TC4Rec; AFx: TC4Fx; const ADb: string);
begin
  for var I: Integer:= Low(CT_LEAST) to High(CT_LEAST) do
  begin
    var Rows: TArray<string>:= TT2f.Col0(AFx, ADb,
      'select ''='' || ifnull(f.index_facts, '''') from symbols s left join symbol_facts f on f.symbol_id = s.id ' +
      'where s.qualified_name = ''FxLoop.' + CT_LEAST[I][0] + '''');
    var Got: string:= if Length(Rows) = 1 then Rows[0] else IntToStr(Length(Rows)) + ' rows';
    ARec.Add('least_' + CT_LEAST[I][0], StartsStr('=', Got) and (ContainsStr(Got, 'least:r=0') = (CT_LEAST[I][1] = '1')), Got);
  end;
end;

procedure ReadBinds(ARec: TC4Rec; AFx: TC4Fx; const ADb: string);
begin
  for var I: Integer:= Low(CT_BINDS) to High(CT_BINDS) do
  begin
    var Rows: TArray<string>:= TT2f.Col0(AFx, ADb,
      'select distinct ''='' || ifnull(t.qualified_name, '''') from refs r join symbols e on e.id = r.enclosing_symbol_id ' +
      'left join symbols t on t.id = r.symbol_id where e.qualified_name = ''FxUse.' + CT_BINDS[I][1] +
      ''' and r.name_text = ''' + CT_BINDS[I][2] + '''');
    var Got: string:= string.Join(' ', Rows);
    ARec.Add(CT_BINDS[I][0], Got = '=' + CT_BINDS[I][3], Got);
  end;
end;

function CheckIds: TArray<string>;
begin
  Result:= ['indexed'];
  for var I: Integer:= Low(CT_EFFECTS) to High(CT_EFFECTS) do Result:= Result + ['effect_' + CT_EFFECTS[I][0]];
  for var I: Integer:= Low(CT_LEAST) to High(CT_LEAST) do Result:= Result + ['least_' + CT_LEAST[I][0]];
  for var I: Integer:= Low(CT_BINDS) to High(CT_BINDS) do Result:= Result + [CT_BINDS[I][0]];
  for var I: Integer:= Low(CT_CALLS) to High(CT_CALLS) do Result:= Result + [CT_CALLS[I][0]];
  Result:= Result + ['call_field_now_method'];
  for var I: Integer:= Low(CT_PURE) to High(CT_PURE) do Result:= Result + [CT_PURE[I][0]];
  for var I: Integer:= Low(CT_MEMBERS) to High(CT_MEMBERS) do Result:= Result + [CT_MEMBERS[I][0]];
end;

procedure TDLTV270extr27StoredFactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v270extr27');
  try
    Fx.Put('src\FxEffect.pas', CT_EFFECT_UNIT);
    Fx.Put('src\FxLoop.pas', CT_LOOP_UNIT);
    Fx.Put('src\FxTypes.pas', CT_TYPES_UNIT);
    Fx.Put('src\FxAlias.pas', CT_ALIAS_UNIT);
    Fx.Put('src\FxUse.pas', CT_USE_UNIT);
    Fx.Put('src\FxBase.pas', CT_BASE_UNIT);
    Fx.Put('src\FxUser.pas', CT_USER_UNIT);
    Fx.Put('src\System.SysUtils.pas', CT_SYSUTILS_UNIT);
    Fx.Put('src\FxOther.pas', CT_OTHER_UNIT);
    Fx.Put('src\FxText.pas', CT_TEXT_UNIT);
    Fx.Put('src\FxGen.pas', CT_GEN_UNIT);
    Fx.Put('src\FxProc.pas', CT_PROC_UNIT);
    Fx.Put('src\FxReach.pas', CT_REACH_UNIT);
    var Db: string:= Fx.P('fx.sqlite');
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep', '--library-db', 'none']);
    FRec.Add('indexed', R.Code = 0, 'exit=' + IntToStr(R.Code));
    ReadEffects(FRec, Fx, Db);
    ReadLeast(FRec, Fx, Db);
    ReadBinds(FRec, Fx, Db);
    ReadCalls(FRec, Fx, Db);
    ReadPure(FRec, Fx, Db);
    ReadMembers(FRec, Fx, Db);
    Fx.Put('src\FxBase.pas', CT_BASE_LATER);
    R:= Fx.Run(['index', Fx.P('src'), '--db', Db, '--deep', '--library-db', 'none']);
    var Later: string:= CallRows(Fx, Db, 'TUser.ViaField', 'FWants');
    FRec.Add('call_field_now_method', (R.Code = 0) and (Later = 'call::1'), Later);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV270extr27StoredFactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV270extr27StoredFactsTest.V270extr27Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V270extr27Check', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV270extr27StoredFactsTest);

end.

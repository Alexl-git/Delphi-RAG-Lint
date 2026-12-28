unit DRagLint.V290.ActingComponents;

{ Form-file components that work although nothing names them: a LiveBindings link moves data because it stands on the form and names
  its two ends itself. Asked by dfm-component-unused. Every class is given by its ancestor; most of them act only when a published
  property makes them act (a link without a control is as dead as a data source without a grid). }

interface

uses
  System.SysUtils
  ;

type
  /// <summary>What the caller knows about the class of the object it asks about.</summary>
  /// <param name="ABase">Leaf name of an ancestor.</param>
  /// <returns>False only when the class is proven not to descend from ABase.</returns>
  TMayDescend = reference to function(const ABase: string): Boolean;

/// <summary>True when the component works by itself: its class descends from one that does, and the property that makes it
/// work is set and none switches it off.</summary>
/// <param name="AClass">Class name as the form file writes it.</param>
/// <param name="AValues">The object's published values, each as 'name=value'; case does not matter.</param>
/// <param name="AMayDescend">Answers for the ancestors of AClass; asked only when the property is set.</param>
/// <returns>False for a component that has to be named by something to do its work.</returns>
function ActsByItself(const AClass: string; const AValues: TArray<string>; const AMayDescend: TMayDescend): Boolean;

/// <summary>Whether ActsByItself knows the class: then its answer stands and the source of the class need not be read.</summary>
/// <param name="AMayDescend">Answers for the ancestors of the class.</param>
/// <returns>True when the class may descend from an entry of the table.</returns>
function IsKnownActing(const AMayDescend: TMayDescend): Boolean;

implementation

uses
  System.StrUtils
  ;

type
  TActing = record
    Base : string;  { ancestor }
    Needs: string;  { '' = acts always; else one of these properties is set ('Name') or has the value ('Name=Value') }
    Off  : string;  { 'Name=Value' that switches it off; '' = none }
    Plain: string;  { the class itself does nothing, only its descendants do; '' = none }
  end;

const
  LIST_SEP  = '|';
  VALUE_SEP = '=';
  NO_VALUES: array[0..2] of string = ('', 'nil', '0');
  ACTING: array[0..34] of TActing = (
    { LiveBindings: every link and expression of a TBindingsList; what it writes to is one of these properties }
    (Base: 'TContainedBindComponent'; Needs: 'Control|ControlComponent|Component|GridControl|ListControl|EditControl|MemoControl|ImageControl|TextControl|CheckControl'),
    { 2.12: the manager takes over the settings of FDManager for the whole program }
    (Base: 'TFDCustomManager'),
    { FireDAC: storage formats, monitor clients, the error and wait dialogs all queries share }
    (Base: 'TFDStanStorageBinLink'),
    (Base: 'TFDStanStorageJSONLink'),
    (Base: 'TFDStanStorageXMLLink'),
    (Base: 'TFDMoniClientLinkBase'),
    (Base: 'TFDGUIxErrorDialog'; Off: 'Enabled=False'),
    (Base: 'TFDGUIxAsyncExecuteDialog'),
    (Base: 'TFDCustomLocalSQL'; Needs: 'Active=True'),
    (Base: 'TFDSQLiteService'; Needs: 'Active=True'),
    { servers: a web module finds its dispatchers itself, a transport and an adapter sign on at the component they name }
    (Base: 'TCustomWebFileDispatcher'),
    (Base: 'THTTPSoapDispatchNode'),
    (Base: 'TWSDLHTMLPublish'),
    (Base: 'TDSHTTPWebDispatcher'),
    (Base: 'TEMSBaseResource'),
    (Base: 'TDSServerTransport'; Needs: 'Server'),
    (Base: 'TkbmMWCustomServerTransport'; Needs: 'Server'),
    { 2.12: chosen by its name in a text, or offered in the print dialog, as soon as it is there }
    (Base: 'TkbmMWCustomStreamFormat'),
    (Base: 'TRPRender'),
    (Base: 'TCustomRESTResponseDataSetAdapter'; Needs: 'Response|ResponseJSON'; Off: 'Active=False'),
    { parts of a form that are seen or change what is seen }
    (Base: 'TControl3D'),
    (Base: 'TEffect'; Off: 'Enabled=False'),
    (Base: 'TdxCustomLayoutItem'; Needs: 'Parent'),
    (Base: 'TdxDockingManager'),
    (Base: 'TcxCustomPropertiesStore'; Off: 'Active=False'),
    { 2.12: they work on the program or its place in the task bar }
    (Base: 'TIdAntiFreezeBase'; Off: 'Active=False'),
    (Base: 'TTaskbarBase'),
    (Base: 'TRzBalloonHints'),
    (Base: 'TCustomTrayIcon'; Needs: 'Visible=True'),
    (Base: 'TCustomJumpList'; Off: 'Enabled=False'),
    (Base: 'TdxTaskbarCustomProgress'; Off: 'Active=False'),
    (Base: 'TStyleBook'; Needs: 'UseStyleManager=True'),
    { exception log; FIBPlus asks the error handler of the program for every database error }
    (Base: 'TEurekaLogEvents'),
    (Base: 'TFIBErrorHandler'),
    { a standard action answers its short cut without a menu or a button; a TAction without OnExecute does nothing }
    (Base: 'TCustomAction'; Needs: 'ShortCut'; Plain: 'TAction')
  );

function IsSet(const ANeed: string; const AValues: TArray<string>): Boolean;
begin
  for var V: string in AValues do
    if ANeed.Contains(VALUE_SEP) then
    begin
      if SameText(V, ANeed) then Exit(True);
    end
    else if StartsText(ANeed + VALUE_SEP, V) and not MatchText(Copy(V, Length(ANeed) + Length(VALUE_SEP) + 1, MaxInt), NO_VALUES) then Exit(True);
  Result:= False;
end;

function ActsByItself(const AClass: string; const AValues: TArray<string>; const AMayDescend: TMayDescend): Boolean;
begin
  for var A: TActing in ACTING do
  begin
    if SameText(AClass, A.Plain) or ((A.Off <> '') and IsSet(A.Off, AValues)) then Continue;
    var Ready: Boolean:= A.Needs = '';
    for var Need: string in A.Needs.Split([LIST_SEP]) do Ready:= Ready or IsSet(Need, AValues);
    if Ready and AMayDescend(A.Base) then Exit(True);
  end;
  Result:= False;
end;

function IsKnownActing(const AMayDescend: TMayDescend): Boolean;
begin
  for var A: TActing in ACTING do
    if AMayDescend(A.Base) then Exit(True);
  Result:= False;
end;

end.
unit DLT.V300FormV1.Classes;

/// <summary>Class facts for the tests of the layout model: a small table, no index.</summary>

interface

uses
  DRagLint.Visual.Model;

type
  /// <summary>Knows the classes of the fixtures. TAcmeBox and TAcmePart are left out on purpose.</summary>
  TDLVisualTable = class(TInterfacedObject, IVisualClasses)
  public
    /// <summary>The facts of a class of the table.</summary>
    /// <param name="pClass">The class.</param>
    /// <param name="pFormPath">Not used.</param>
    /// <returns>The facts; opaque when the table has no row.</returns>
    function FactsOf(const pClass, pFormPath: string): TVisualClassFacts;
  end;

implementation

uses
  System.SysUtils,
  System.Types,
  System.Generics.Collections;

type
  TClassRow = record
    Name: string;
    Role: TVisualRole;
    Props: string;
    Defaults: string;
  end;

const
  TAB_INSET: TRect = (Left: 4; Top: 24; Right: 4; Bottom: 4);
  TABLE: array[0..22] of TClassRow = (
    (Name: 'TLabel'; Role: vrLabel; Props: 'AutoSize,Caption'; Defaults: 'AutoSize=True'),
    (Name: 'TcxLabel'; Role: vrLabel; Props: 'AutoSize,Caption'; Defaults: 'AutoSize=True'),
    (Name: 'TEdit'; Role: vrEdit; Props: 'BorderStyle'; Defaults: 'BorderStyle=bsSingle'),
    (Name: 'TButton'; Role: vrButton; Props: 'Caption'; Defaults: ''),
    (Name: 'TSpeedButton'; Role: vrButton; Props: 'Caption,Glyph'; Defaults: ''),
    (Name: 'TCheckBox'; Role: vrCheck; Props: 'Caption'; Defaults: ''),
    (Name: 'TGroupBox'; Role: vrGroup; Props: 'Caption'; Defaults: ''),
    (Name: 'TPanel'; Role: vrPanel; Props: 'BorderStyle,BevelInner,BevelOuter,BevelWidth,BorderWidth';
     Defaults: 'BorderStyle=bsNone,BevelInner=bvNone,BevelOuter=bvRaised,BevelWidth=1'),
    (Name: 'TScrollBox'; Role: vrScroll; Props: 'BorderStyle'; Defaults: 'BorderStyle=bsSingle'),
    (Name: 'TPageControl'; Role: vrPages; Props: 'ActivePage'; Defaults: ''),
    (Name: 'TOwnPages'; Role: vrPages; Props: 'ActivePage'; Defaults: ''),
    (Name: 'TTabSheet'; Role: vrPage; Props: 'Caption,TabVisible'; Defaults: ''),
    (Name: 'TcxPageControl'; Role: vrPages; Props: 'ActivePage'; Defaults: ''),
    (Name: 'TcxTabSheet'; Role: vrPage; Props: 'Caption,TabVisible'; Defaults: ''),
    (Name: 'TNotebook'; Role: vrPages; Props: 'PageIndex'; Defaults: 'PageIndex=0'),
    (Name: 'TPage'; Role: vrPage; Props: 'Caption'; Defaults: ''),
    (Name: 'TDBCtrlGrid'; Role: vrRepeater; Props: 'PanelWidth,PanelHeight,BorderStyle'; Defaults: 'BorderStyle=bsSingle'),
    (Name: 'TStatusBar'; Role: vrBar; Props: 'Align'; Defaults: 'Align=alBottom'),
    (Name: 'TTimer'; Role: vrNonVisual; Props: ''; Defaults: ''),
    (Name: 'TDataMod'; Role: vrNonVisual; Props: ''; Defaults: ''),
    (Name: 'TAcmeReport'; Role: vrReport; Props: ''; Defaults: ''),
    (Name: 'TPartFrame'; Role: vrForm; Props: ''; Defaults: ''),
    (Name: 'TInnerFrame'; Role: vrForm; Props: ''; Defaults: ''));

function TDLVisualTable.FactsOf(const pClass, pFormPath: string): TVisualClassFacts;
begin
  for var Row in TABLE do
    if SameText(Row.Name, pClass) then
    begin
      Result:= TVisualClassFacts.Opaque(pClass, 'test table');
      Result.Role:= Row.Role;
      Result.Windowed:= if Row.Role in [vrLabel, vrNonVisual] then vaNo else vaYes;
      Result.PublishedProps:= Row.Props.Split([',']);
      for var Item in Row.Defaults.Split([','], TStringSplitOptions.ExcludeEmpty) do
        Result.Defaults:= Result.Defaults + [TPair<string, string>.Create(Item.Split(['='])[0], Item.Split(['='])[1])];
      Result.ClientInsetKnown:= SameText(pClass, 'TPageControl') or SameText(pClass, 'TOwnPages') or SameText(pClass, 'TNotebook');
      if SameText(pClass, 'TPageControl') or SameText(pClass, 'TOwnPages') then
        Result.ClientInset:= TAB_INSET;
      Exit;
    end;
  Result:= TVisualClassFacts.Opaque(pClass, 'not in the test table');
end;

end.

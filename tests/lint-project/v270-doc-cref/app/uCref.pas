unit uCref;

interface

uses
  Vendor.Missing, LibBase, uCrefOrders;

type
  /// <summary>Uses <see cref="TOrder"/>, <see cref="TOrder.Post"/> and <see cref="uCrefOrders.TOrder.Total"/>.</summary>
  /// <remarks>
  /// Renamed method: <see cref="TOrder.PostAll"/>. HIT-LIB
  /// Renamed method: <see cref="TInvoice.PostAll"/>. HIT
  /// Renamed class: <see cref="TPurchase"/>. HIT-LIB
  /// Member of a class that is gone: <see cref="TPurchase.Post"/>. HIT-LIB
  /// The unit has no such type: <see cref="uCrefOrders.TReturn"/>. HIT
  /// <seealso cref="uCrefOrders|TOrder.Ship"/> HIT-LIB
  /// </remarks>
  TReader = class
  public
    /// <summary>Inherited here <see cref="TBigOrder.Post"/>, from the library <see cref="TBigOrder.Open"/>, from TObject
    /// <see cref="TBigOrder.Free"/>.</summary>
    /// <param name="pOrder">See <see cref="osPosted"/> and <see cref="TOrderState.osNew"/>.</param>
    /// <exception cref="TOrder.Missing">HIT-LIB</exception>
    /// <seealso cref="uCrefOrders|TOrder.Post"/>
    procedure Read(pOrder: TOrder);
    /// <summary>Unknown to the index: ancestor <see cref="TOrphan.Anything"/>, alias <see cref="TOrderAlias.Anything"/>,
    /// conditional branch <see cref="TOrder.Rollback"/>, a unit no index holds <see cref="Vendor.Missing.TThing"/>,
    /// another help topic <see cref="Z:orders"/>.</summary>
    procedure Silent;
    /// <summary>Notations: <see cref="TBox{T}.Item"/>, <see cref="TBox&lt;T&gt;"/>, <see cref="M:uCrefOrders.TOrder.Post()"/>,
    /// a unit without its scope <see cref="LibScoped"/>, <see cref="LibScoped.TScopedThing.Run"/>,
    /// <see cref="Integer"/>, <see cref="nil"/>, <see langword="True"/>.</summary>
    procedure Notations;
    /// <summary>What the documenter writes is not checked here.</summary>
    /// <exception cref="EGone"><!-- drag-lint:auto exc -->via uCref.TReader.Silent</exception>
    /// <remarks>
    /// <!-- drag-lint:auto BEGIN -->
    /// <seealso cref="uCrefOrders.TOrder.Gone"/>
    /// <!-- drag-lint:auto END -->
    /// </remarks>
    procedure Generated;
  end;

implementation

procedure TReader.Read(pOrder: TOrder);
begin
end;

procedure TReader.Silent;
begin
end;

procedure TReader.Notations;
begin
end;

procedure TReader.Generated;
begin
end;

end.

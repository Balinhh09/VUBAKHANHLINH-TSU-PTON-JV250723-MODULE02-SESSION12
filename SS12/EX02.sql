-- Stored Procedure sp_create_order
delimiter //
create procedure sp_create_order(in p_customer_id int,
									p_product_id int,
                                    p_quantity int,
                                    p_price decimal(10,2))
begin        
	declare current_quantity int;
    declare new_order_id int;
    declare new_Total_amount decimal(10,2);
    
    set new_Total_amount = p_quantity * p_price;
	
    start transaction;
    
    select stock_quantity
    from inventory
    where product_id = p_product_id
    for update;
    
    if current_quantity is null or p_quantity > v_current_stock then
		signal sqlstate '45000' set message_text = 'Số lượng tồn kho không đủ.';
    else
		insert into orders(customer_id,total_amount,status) values
		(p_customer_id,new_Total_amount,'Pending');
		
        set new_order_id = LAST_INSERT_ID();
        
        insert into order_items(order_id,product_id,quantity,price) values
		(new_order_id,p_product_id,p_quantity,p_price);
        
        update inventory
        set stock_quantity = stock_quantity - p_quantity
        where product_id = p_product_id;
        
        commit;
        
	end if;
end //
delimiter ;

call sp_create_order(1,2,3,2.00);

SELECT * FROM orders WHERE order_id = LAST_INSERT_ID();
SELECT stock_quantity FROM inventory WHERE product_id = 1;

CALL sp_create_order(1, 1, 100, 1200.00);

-- Stored Procedure sp_pay_order
delimiter //
create procedure sp_pay_order(in p_order_id int,
								 p_payment_method VARCHAR(50))
begin

	DECLARE v_status VARCHAR(20);
    DECLARE v_total_amount DECIMAL(10, 2);
    
	start transaction;
    
    SELECT status, total_amount
    INTO v_status, v_total_amount 
    FROM orders 
    WHERE order_id = p_order_id
    FOR UPDATE;
    
    if v_status <> 'Pending' THEN
		rollback;
        signal sqlstate '45000' set message_text 
        = 'Chỉ được chỉnh sửa đơn hàng ở trạng thái Pending.';
	else
		insert into payments(order_id,amount,payment_method)
        values (p_order_id,v_total_amount,p_payment_method);
        
        update orders
        set status = 'Completed'
        where order_id = p_order_id;
        
        commit;
	end if;
end //
delimiter ;

call sp_pay_order(16,'Credit Card');

select *
from payments;

-- Stored Procedure sp_cancel_order
delimiter //
create procedure sp_cancel_order(in p_order_id int)
begin
	declare v_status varchar(20);

	start transaction;
    
    SELECT status INTO v_status 
    FROM orders 
    WHERE order_id = p_order_id
    FOR UPDATE;
    
    if v_status <> 'Pending' then
		rollback;
        signal sqlstate '45000' set message_text 
        = 'Chỉ được hủy đơn hàng ở trạng thái Pending.';
	else
		update inventory i
        join order_items oi on i.product_id = oi.product_id
		set i.stock_quantity = i.stock_quantity + oi.quantity
		where oi.product_id = p_order_id;
        
		DELETE FROM order_items
        WHERE order_id = p_order_id;

		UPDATE orders
        SET status = 'Cancelled'
        WHERE order_id = p_order_id;
						
		commit;
	end if;
end //
delimiter ;

call sp_cancel_order(17);

-- Sử dụng lệnh DROP PROCEDURE để xóa tất cả các Stored Procedure đã tạo.
drop procedure sp_pay_order;
drop procedure sp_cancel_order;
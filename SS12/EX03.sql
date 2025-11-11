CREATE TABLE order_logs (
    log_id INT PRIMARY KEY AUTO_INCREMENT,
    order_id INT NOT NULL,
    old_status ENUM('Pending', 'Completed', 'Cancelled'),
    new_status ENUM('Pending', 'Completed', 'Cancelled'),
    log_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    
    FOREIGN KEY (order_id) REFERENCES orders(order_id) ON DELETE CASCADE
);

-- Tạo một Trigger có tên before_insert_check_payment. Trigger này sẽ được
-- kích hoạt trước khi chèn dữ liệu vào bảng payments. Nó sẽ kiểm tra xem số tiền
-- thanh toán (amount) có khớp với tổng tiền đơn hàng (total_amount) hay không.
-- Nếu không khớp, Trigger sẽ báo lỗi SQLSTATE '45000'.
DELIMITER //
CREATE TRIGGER before_insert_check_payment
BEFORE INSERT ON payments
FOR EACH ROW
BEGIN
    DECLARE v_total_amount DECIMAL(10, 2);

    SELECT total_amount INTO v_total_amount
    FROM orders
    WHERE order_id = NEW.order_id;
    
    IF NEW.amount <> v_total_amount THEN
    
        SIGNAL SQLSTATE '45000' 
        SET MESSAGE_TEXT = 'Số tiền thanh toán không khớp với Tổng tiền đơn hàng.';
    END IF;
    
END //

DELIMITER ;

insert into payments(order_id,amount,payment_method)
values (17,16.00,'PayPal');

insert into payments(order_id,amount,payment_method)
values (18,1.00,'PayPal');

drop trigger before_insert_check_payment;

-- Tạo một Trigger có tên after_update_order_status. Trigger này sẽ được kích hoạt
-- sau khi cập nhật trạng thái của đơn hàng trong bảng orders. Nếu trạng thái có
-- sự thay đổi (OLD.status khác NEW.status), Trigger sẽ tự động ghi log vào bảng
-- order_logs.
delimiter //
create trigger after_update_order_status
after update on orders
for each row
begin
	if old.status <> new.status then
		insert into order_logs(order_id,old_status,new_status)
        values (new.order_id,old.status,new.status);
	end if;
end //
delimiter ;

update orders
set status = 'Pending'
where order_id = 18;

select *
from order_logs;

-- Tạo một Stored Procedure có tên sp_update_order_status_with_payment.
DELIMITER //

CREATE PROCEDURE sp_update_order_status_with_payment(
    IN p_order_id INT,
    IN p_new_status VARCHAR(20),
    IN p_payment_amount DECIMAL(10, 2), 
    IN p_payment_method VARCHAR(50)
)
BEGIN
    DECLARE v_current_status VARCHAR(20);
    DECLARE v_total_amount DECIMAL(10, 2);
    DECLARE EXIT HANDLER FOR SQLEXCEPTION
    BEGIN
        ROLLBACK; 
        RESIGNAL; 
    END;
    
    START TRANSACTION;

    SELECT status, total_amount 
    INTO v_current_status, v_total_amount 
    FROM orders 
    WHERE order_id = p_order_id
    FOR UPDATE; 

    IF v_current_status = p_new_status THEN
        SIGNAL SQLSTATE '45000' 
        SET MESSAGE_TEXT = CONCAT('Lỗi: Đơn hàng đã ở trạng thái: ', v_current_status);
    ELSE
        IF p_new_status = 'Completed' THEN
            INSERT INTO payments (order_id, amount, payment_method)
            VALUES (p_order_id, p_payment_amount, p_payment_method);
        END IF;

        UPDATE orders
        SET status = p_new_status
        WHERE order_id = p_order_id;
        
    END IF;

    COMMIT;

END //
DELIMITER ;	
format binary as 'img'
org 7c00h

;Código para leer desde HDD:
	mov	ah,0x02      ;usar el BIOS para cargar
	mov	al,0x04      ;cantidad de sectores
	mov	ch,0x00
	mov	cl,0x02      ;a partir del segundo sector lógico
	mov	dh,0x00
	mov	dl,0x80      ;del primer disco duro
	mov	bx,0x800     ;y escribir el contenido en 0x800:0
	mov	es,bx
	mov	bx,0x0000
    @@: int	0x13
	jc	@b

	jmp	8000h	     ;poner en ejecución el código cargado en HDD

times 510-($-$$) db 0
		 dw 0aa55h

org 8000h

; Setup interrupt handlers
mov ax, 0
mov es, ax

; Install timer interrupt (IRQ 0)
mov word [es:08h*4], timer
mov word [es:08h*4+2], cs

; Install keyboard interrupt (IRQ 1)
mov word [es:09h*4], teclado
mov word [es:09h*4+2], cs

; Install RTC interrupt (IRQ 8)
mov word [es:70h*4], show_time
mov word [es:70h*4+2], cs

; Enable interrupts
sti

jmp game_start

;Variables del juego
player_x dw 158        ;posición X del jugador (en píxeles)
player_y dw 196        ;posición Y del jugador (cerca del fondo)
old_x dw 158	       ;posición anterior X para borrar
old_y dw 196	       ;posición anterior Y para borrar
game_running db 1
segundos db 0		; Contador de segundos
game_seconds dw 0	; Contador de segundos (palabra)
key_s_pressed db 0	; Flag para tecla S
key_d_pressed db 0	; Flag para tecla D

; Variables para obstáculos - CORREGIDO
MAX_OBSTACLES equ 5
obstacles_x dw 0,0,0,0,0     ; Solo 5 elementos
obstacles_y dw 0,0,0,0,0     ; Solo 5 elementos  
obstacles_active db 0,0,0,0,0 ; Solo 5 elementos
obstacle_spawn_counter db 0	  ; Contador para spawn de obstáculos
last_spawn_time dw 0		  ; Último tiempo de spawn
obstacle_fall_counter db 0	  ; Contador para ralentizar caída
random_seed dw 12		  ; Semilla para números aleatorios

;Código principal del juego
game_start:
	mov	ax,0013h     ;establecer modo de video gráfico 320x200 256 colores
	int	10h
	
	call	clear_screen
	call	draw_player
	
	; Inicializar semilla aleatoria con tiempo
	mov	ax, [game_seconds]
	add	ax, 0x1234
	mov	[random_seed], ax
	
	; Spawn primer obstáculo
	call	spawn_obstacle
	
game_loop:
	cmp	[game_running], 0
	je	game_exit
	
	call	check_input
	call	update_obstacles
	call	update_display
	call	check_collisions
	
	;Pequeña pausa más corta
	mov	cx, 0x1FFF
pause_loop:
	nop
	loop	pause_loop
	
	jmp	game_loop

game_exit:
	mov	ax,0003h     ;volver a modo texto
	int	10h
	jmp $

;Limpiar pantalla (negro)
clear_screen:
	mov	ax, 0xA000
	mov	es, ax
	mov	di, 0
	mov	cx, 320*200
	mov	al, 0	      ;color negro
	rep	stosb
	ret

;Dibujar jugador (cuadrado verde 4x4 píxeles)
draw_player:
	;Borrar posición anterior ANTES de actualizar las variables
	call	clear_player_area
	
	;Ahora actualizar posición actual como posición anterior para la próxima vez
	mov	ax, [player_x]
	mov	[old_x], ax
	mov	ax, [player_y]
	mov	[old_y], ax
	
	;Dibujar nuevo cuadrado verde
	mov	ax, 0xA000
	mov	es, ax
	
	mov	cx, 4	      ;4 filas
	mov	bx, [player_y]
draw_pixel_rows:
	push	cx
	
	;Calcular offset: y * 320 + x
	mov	ax, bx
	mov	dx, 320
	mul	dx
	add	ax, [player_x]
	mov	di, ax
	
	mov	cx, 4	      ;4 columnas
	mov	al, 2	      ;color verde
draw_pixel_cols:
	mov	[es:di], al
	inc	di
	loop	draw_pixel_cols
	
	inc	bx
	pop	cx
	loop	draw_pixel_rows
	ret

;Limpiar área del jugador anterior
clear_player_area:
	mov	ax, 0xA000
	mov	es, ax
	
	mov	cx, 4	      ;4 filas
	mov	bx, [old_y]
clear_pixel_rows:
	push	cx
	
	;Calcular offset: y * 320 + x
	mov	ax, bx
	mov	dx, 320
	mul	dx
	add	ax, [old_x]
	mov	di, ax
	
	mov	cx, 4	      ;4 columnas
	mov	al, 0	      ;color negro
clear_pixel_cols:
	mov	[es:di], al
	inc	di
	loop	clear_pixel_cols
	
	inc	bx
	pop	cx
	loop	clear_pixel_rows
	ret

;Verificar entrada del teclado
check_input:
    cli ; Deshabilitar interrupciones temporalmente
    
    ;Verificar tecla S (mover izquierda)
    cmp byte [key_s_pressed], 1
    jne check_d_key
    mov byte [key_s_pressed], 0
    
    cmp [player_x], 0
    je	check_d_key
    sub [player_x], 2	; Movimiento más suave

check_d_key:
    ;Verificar tecla D (mover derecha)
    cmp byte [key_d_pressed], 1
    jne check_esc_protected
    mov byte [key_d_pressed], 0
    
    cmp [player_x], 314
    jae check_esc_protected
    add [player_x], 2	; Movimiento más suave

check_esc_protected:
    sti ; Rehabilitar interrupciones
    
    ;Verificar si hay tecla ESC presionada
    mov ah, 1
    int 16h
    jz	no_key
    
    mov ah, 0
    int 16h
    cmp al, 27
    je	exit_game

no_key:
    ret

exit_game:
	mov	byte [game_running], 0
	ret

;Actualizar pantalla
update_display:
	call	draw_player
	call	draw_obstacles
	ret

; Generador de números pseudo-aleatorios mejorado
get_random:
	; Linear Congruential Generator: next = (a * seed + c) mod m
	mov	ax, [random_seed]
	mov	bx, 25173	; multiplicador
	mul	bx
	add	ax, 13849	; incremento
	mov	[random_seed], ax
	ret		; resultado en AX

; Spawn nuevo obstáculo - PROTEGIDO
spawn_obstacle:
    ; Buscar slot libre
    mov bx, 0
    mov cx, MAX_OBSTACLES
find_free_slot:
    cmp byte [obstacles_active + bx], 0
    je	found_slot
    inc bx
    loop	find_free_slot
    ret ; No hay slots libres

found_slot:
    ; Activar obstáculo
    mov byte [obstacles_active + bx], 1
    
    ; Posición Y inicial (arriba de la pantalla)
    mov ax, bx
    shl ax, 1		; *2 porque son words
    mov si, ax
    mov word [obstacles_y + si], 0
    
    ; Generar posición X con protección
    call	get_random
    cmp ax, 0		; Proteger contra división por 0
    jne safe_divide
    mov ax, 1
safe_divide:
    mov dx, 0
    mov cx, 304 	; 320 - 8 (ancho obstáculo) - 8 (margen)
    div cx
    add dx, 8		; Margen izquierdo
    mov word [obstacles_x + si], dx
    ret

; Actualizar obstáculos - Velocidad estilo Tetris
update_obstacles:
	; Verificar si debe spawnearse nuevo obstáculo (cada 4-6 segundos, aleatorio)
	mov	ax, [game_seconds]
	mov	bx, [last_spawn_time]
	sub	ax, bx
	
	; Tiempo de spawn aleatorio entre 4 y 7 segundos
	call	get_random
	mov	dx, 0
	mov	cx, 4		; rango de 0-3
	div	cx
	add	dx, 4		; 4-7 segundos
	
	cmp	ax, dx
	jl	update_existing
	
	; Actualizar tiempo de último spawn
	mov	ax, [game_seconds]
	mov	[last_spawn_time], ax
	call	spawn_obstacle

update_existing:
	; Incrementar contador de caída (MUY lento como Tetris)
	inc	byte [obstacle_fall_counter]
	cmp	byte [obstacle_fall_counter], 60	; Caer cada 60 frames (muy lento)
	jl	no_fall
	mov	byte [obstacle_fall_counter], 0
	
	; Actualizar posición de obstáculos existentes
	mov	bx, 0
	mov	cx, MAX_OBSTACLES
update_loop:
	cmp	byte [obstacles_active + bx], 0
	je	next_obstacle
	
	; Calcular índice para arrays de words
	mov	ax, bx
	shl	ax, 1		; *2 porque son words
	mov	si, ax
	
	; Borrar obstáculo en posición actual
	call	clear_obstacle
	
	; Mover hacia abajo 1 píxel (muy lento estilo Tetris)
	add	word [obstacles_y + si], 1
	
	; Verificar si salió de pantalla
	cmp	word [obstacles_y + si], 200
	jl	next_obstacle
	
	; Desactivar obstáculo
	mov	byte [obstacles_active + bx], 0

next_obstacle:
	inc	bx
	loop	update_loop

no_fall:
	ret

; Dibujar todos los obstáculos - Fixed indexing
draw_obstacles:
	mov	bx, 0
	mov	cx, MAX_OBSTACLES
draw_obs_loop:
	cmp	byte [obstacles_active + bx], 0
	je	next_draw
	
	; Calcular índice para arrays de words
	mov	ax, bx
	shl	ax, 1		; *2 porque son words
	mov	si, ax
	call	draw_single_obstacle

next_draw:
	inc	bx
	loop	draw_obs_loop
	ret

; Dibujar un obstáculo (cuadrado rojo 8x8) - CORREGIDO
draw_single_obstacle:
    push	bx
    push	si
    push	cx
    push	dx
    
    mov ax, 0xA000
    mov es, ax
    
    mov cx, 8	      ; 8 filas (más grande)
    mov dx, [obstacles_y + si]
draw_obs_rows:
    push	cx
    
    ; Calcular offset: y * 320 + x - CORREGIDO
    mov ax, dx
    mov bx, 320 	; CAMBIO: usar BX en lugar de CX
    mul bx		; CAMBIO: multiplicar por BX
    add ax, [obstacles_x + si]
    mov di, ax
    
    mov cx, 8	      ; 8 columnas (más grande)
    mov al, 12	      ; color rojo brillante
draw_obs_cols:
    mov [es:di], al
    inc di
    loop	draw_obs_cols
    
    inc dx
    pop cx
    loop	draw_obs_rows
    
    pop dx
    pop cx
    pop si
    pop bx
    ret

; Limpiar un obstáculo - CORREGIDO
clear_obstacle:
    push	bx
    push	si
    push	cx
    push	dx
    
    mov ax, 0xA000
    mov es, ax
    
    mov cx, 8	      ; 8 filas (más grande)
    mov dx, [obstacles_y + si]
clear_obs_rows:
    push	cx
    
    ; Calcular offset: y * 320 + x - CORREGIDO
    mov ax, dx
    mov bx, 320 	; CAMBIO: usar BX en lugar de CX
    mul bx		; CAMBIO: multiplicar por BX
    add ax, [obstacles_x + si]
    mov di, ax
    
    mov cx, 8	      ; 8 columnas (más grande)
    mov al, 0	      ; color negro
clear_obs_cols:
    mov [es:di], al
    inc di
    loop	clear_obs_cols
    
    inc dx
    pop cx
    loop	clear_obs_rows
    
    pop dx
    pop cx
    pop si
    pop bx
    ret

; Verificar colisiones - Fixed para obstáculos 8x8
check_collisions:
    mov bx, 0
    mov cx, MAX_OBSTACLES
collision_loop:
    cmp byte [obstacles_active + bx], 0
    je	next_collision
    
    ; Calcular índice para arrays de words
    mov ax, bx
    shl ax, 1		; *2 porque son words
    mov si, ax
    
    ; Verificar colisión con jugador
    ; Jugador: (player_x, player_y) tamaño 4x4
    ; Obstáculo: (obstacles_x[si], obstacles_y[si]) tamaño 8x8
    
    ; Verificar solapamiento en X
    mov ax, [player_x]
    add ax, 4		; Extremo derecho del jugador
    cmp ax, [obstacles_x + si]
    jle next_collision	; No hay solapamiento
    
    mov ax, [obstacles_x + si]
    add ax, 8		; Extremo derecho del obstáculo (8x8)
    cmp ax, [player_x]
    jle next_collision	; No hay solapamiento
    
    ; Verificar solapamiento en Y
    mov ax, [player_y]
    add ax, 4		; Extremo inferior del jugador
    cmp ax, [obstacles_y + si]
    jle next_collision	; No hay solapamiento
    
    mov ax, [obstacles_y + si]
    add ax, 8		; Extremo inferior del obstáculo (8x8)
    cmp ax, [player_y]
    jle next_collision	; No hay solapamiento
    
    ; Colisión detectada
    mov byte [game_running], 0
    ret

next_collision:
    inc bx
    loop	collision_loop
    ret

;ISR para timer - MEJORADO
timer:
    pushf
    push ax
    push bx
    
    inc byte [segundos]
    cmp byte [segundos], 18
    jl	timer_done
    mov byte [segundos], 0
    inc word [game_seconds]
    
timer_done:
    mov al,20h
    out 20h,al
    
    pop bx
    pop ax
    popf
iret

;ISR para teclado - MEJORADO
teclado:
    pushf
    push ax
    push bx
    
    in	al, 60h
    test	al, 80h 	;verificar si está presionada o liberada
    jnz key_released
    
    cmp al, 1Fh 	;scan code de 'S'
    je	key_s_down
    cmp al, 20h 	;scan code de 'D'
    je	key_d_down
    jmp key_released

key_s_down:
    mov byte [key_s_pressed], 1
    jmp key_released

key_d_down:
    mov byte [key_d_pressed], 1

key_released:
    mov al, 20h
    out 20h, al
    
    pop bx
    pop ax
    popf
    iret

;ISR para RTC (no usado por ahora)
show_time:
	mov	al,0ch
	out	70h,al
	in	al,71h
	mov	al,20h
	out	0a0h,al
	out	20h,al
iret

times (4*512)-($-$$) db 0
